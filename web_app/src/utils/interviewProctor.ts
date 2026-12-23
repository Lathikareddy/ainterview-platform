import { FaceLandmarker, FilesetResolver, ObjectDetector } from '@mediapipe/tasks-vision';

export type ViolationType =
  | 'looking_away'
  | 'no_face'
  | 'multiple_faces'
  | 'phone_detected'
  | 'tab_switch'
  | 'external_screen'
  | 'screen_share'
  | 'extension_detected'
  | 'clipboard_blocked'
  | 'devtools_shortcut'
  | 'fullscreen_exit';

export interface ProctorViolation {
  id: string;
  type: ViolationType;
  title: string;
  severity: 'warning' | 'critical';
  message: string;
  timestamp: string;
  warningNumber: number;
}

export interface ProctorState {
  integrityScore: number;
  warningCount: number;
  maxWarnings: number;
  limitExceeded: boolean;
  visionStatus: 'initializing' | 'active' | 'unavailable';
  eyeContactOk: boolean;
  faceCount: number;
  phoneDetected: boolean;
  externalScreenDetected: boolean;
  screenShareDetected: boolean;
  extensionDetected: boolean;
  isFullscreen: boolean;
  activeWarning: ProctorViolation | null;
  violations: ProctorViolation[];
}

export const MAX_PROCTOR_WARNINGS = 4;

const VIRTUAL_CAM_PATTERN =
  /obs|virtual|screen|capture|manycam|splitcam|droidcam|xsplit|camtwist|ndi|snap camera/i;

const SUSPICIOUS_EXT_PATTERN =
  /interview[-_]?copilot|cluely|parakeet|finalround|cheat[-_]?overlay|ai[-_]?assistant[-_]?overlay/i;

export class InterviewProctor {
  private state: ProctorState = {
    integrityScore: 100,
    warningCount: 0,
    maxWarnings: MAX_PROCTOR_WARNINGS,
    limitExceeded: false,
    visionStatus: 'initializing',
    eyeContactOk: true,
    faceCount: 1,
    phoneDetected: false,
    externalScreenDetected: false,
    screenShareDetected: false,
    extensionDetected: false,
    isFullscreen: Boolean(document.fullscreenElement),
    activeWarning: null,
    violations: [],
  };

  private listeners = new Set<(state: ProctorState) => void>();
  private videoEl: HTMLVideoElement | null = null;
  private faceLandmarker: FaceLandmarker | null = null;
  private objectDetector: ObjectDetector | null = null;
  private visionLoopTimer: number | null = null;
  private envCheckTimer: number | null = null;
  private blurTimer: number | null = null;
  private mutationObserver: MutationObserver | null = null;
  private destroyed = false;

  private lastAlertAt: Partial<Record<ViolationType, number>> = {};
  private awayStreak = 0;
  private noFaceStreak = 0;
  private multiFaceStreak = 0;
  private phoneStreak = 0;
  private lastVideoTime = -1;
  private enteredFullscreen = false;
  private suppressBlurUntil = 0;
  private initialExtResources = new Set<string>();

  private originalGetDisplayMedia:
    | ((constraints?: MediaStreamConstraints) => Promise<MediaStream>)
    | null = null;

  getState(): ProctorState {
    return this.state;
  }

  subscribe(cb: (state: ProctorState) => void): () => void {
    this.listeners.add(cb);
    cb(this.state);
    return () => {
      this.listeners.delete(cb);
    };
  }

  private update(patch: Partial<ProctorState>) {
    if (this.destroyed) return;
    this.state = { ...this.state, ...patch };
    this.listeners.forEach((cb) => cb(this.state));
  }

  dismissActiveWarning() {
    if (this.state.limitExceeded) return;
    this.update({ activeWarning: null });
  }

  /** Suppresses false blur alerts when browser opens permission/fullscreen prompts. */
  suppressTemporaryBlur(ms = 4000) {
    this.suppressBlurUntil = Math.max(this.suppressBlurUntil, Date.now() + ms);
  }

  async toggleFullscreen() {
    try {
      this.suppressTemporaryBlur(2500);
      if (!document.fullscreenElement) {
        await document.documentElement.requestFullscreen();
        this.enteredFullscreen = true;
      } else {
        await document.exitFullscreen();
      }
      this.update({ isFullscreen: Boolean(document.fullscreenElement) });
    } catch {
      // Browser may block fullscreen if not user-initiated
    }
  }

  private recordViolation(
    type: ViolationType,
    title: string,
    severity: 'warning' | 'critical',
    message: string,
    cooldownMs = 5500
  ) {
    if (this.destroyed || this.state.limitExceeded) return;
    const now = Date.now();
    const prev = this.lastAlertAt[type] ?? 0;
    if (now - prev < cooldownMs) return;
    this.lastAlertAt[type] = now;

    const nextCount = this.state.warningCount + 1;
    const limitExceeded = nextCount >= this.state.maxWarnings;

    const violation: ProctorViolation = {
      id: `${type}-${now}`,
      type,
      title,
      severity,
      message,
      timestamp: new Date().toLocaleTimeString([], {
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
      }),
      warningNumber: nextCount,
    };

    const penalty = severity === 'critical' ? 25 : 15;
    const nextScore = Math.max(0, this.state.integrityScore - penalty);

    this.update({
      integrityScore: nextScore,
      warningCount: nextCount,
      limitExceeded,
      activeWarning: violation,
      violations: [violation, ...this.state.violations].slice(0, 30),
    });
  }

  start() {
    // Snapshot existing extension resources before interview starts so we detect active changes
    try {
      const entries = performance.getEntriesByType('resource') as PerformanceResourceTiming[];
      entries.forEach((e) => {
        if (/^(chrome-extension|moz-extension|safari-extension):\/\//i.test(e.name)) {
          this.initialExtResources.add(e.name);
        }
      });
    } catch {
      // Ignore
    }

    this.setupBrowserGuards();
    this.runEnvironmentAudit();
    this.envCheckTimer = window.setInterval(() => this.runEnvironmentAudit(), 5000);
    void this.initVisionModels();
  }

  attachVideo(video: HTMLVideoElement | null) {
    this.videoEl = video;
    if (video && this.visionLoopTimer === null) {
      this.visionLoopTimer = window.setInterval(() => this.processVideoFrame(), 350);
    }
  }

  private async initVisionModels() {
    const base = import.meta.env.BASE_URL || '/';
    const localWasmPath = `${base}mediapipe/wasm`;
    const localFaceModel = `${base}mediapipe/models/face_landmarker.task`;
    const localObjectModel = `${base}mediapipe/models/efficientdet_lite0.tflite`;

    try {
      let vision;
      try {
        vision = await FilesetResolver.forVisionTasks(localWasmPath);
      } catch {
        vision = await FilesetResolver.forVisionTasks(
          'https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@1.5.0/wasm'
        );
      }
      if (this.destroyed) return;

      // Load ObjectDetector (phone detection) and FaceLandmarker (eye contact) independently
      const loadObj = ObjectDetector.createFromOptions(vision, {
        baseOptions: { modelAssetPath: localObjectModel, delegate: 'CPU' },
        scoreThreshold: 0.25,
        maxResults: 8,
        runningMode: 'VIDEO',
      })
        .then((detector) => {
          if (this.destroyed) {
            detector.close();
            return;
          }
          this.objectDetector = detector;
          this.update({ visionStatus: 'active' });
        })
        .catch(() => {
          // Try CDN fallback if local model fails
          return ObjectDetector.createFromOptions(vision, {
            baseOptions: {
              modelAssetPath:
                'https://storage.googleapis.com/mediapipe-models/object_detector/efficientdet_lite0/float16/1/efficientdet_lite0.tflite',
              delegate: 'CPU',
            },
            scoreThreshold: 0.25,
            maxResults: 8,
            runningMode: 'VIDEO',
          })
            .then((detector) => {
              if (this.destroyed) {
                detector.close();
                return;
              }
              this.objectDetector = detector;
              this.update({ visionStatus: 'active' });
            })
            .catch(() => null);
        });

      const loadFace = FaceLandmarker.createFromOptions(vision, {
        baseOptions: { modelAssetPath: localFaceModel, delegate: 'CPU' },
        outputFaceBlendshapes: true,
        runningMode: 'VIDEO',
        numFaces: 3,
      })
        .then((landmarker) => {
          if (this.destroyed) {
            landmarker.close();
            return;
          }
          this.faceLandmarker = landmarker;
          this.update({ visionStatus: 'active' });
        })
        .catch(() => {
          return FaceLandmarker.createFromOptions(vision, {
            baseOptions: {
              modelAssetPath:
                'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task',
              delegate: 'CPU',
            },
            outputFaceBlendshapes: true,
            runningMode: 'VIDEO',
            numFaces: 3,
          })
            .then((landmarker) => {
              if (this.destroyed) {
                landmarker.close();
                return;
              }
              this.faceLandmarker = landmarker;
              this.update({ visionStatus: 'active' });
            })
            .catch(() => null);
        });

      await Promise.allSettled([loadObj, loadFace]);
      if (!this.destroyed && !this.objectDetector && !this.faceLandmarker) {
        this.update({ visionStatus: 'unavailable' });
      }
    } catch {
      this.update({ visionStatus: 'unavailable' });
    }
  }

  private processVideoFrame() {
    const video = this.videoEl;
    if (
      this.destroyed ||
      this.state.limitExceeded ||
      !video ||
      video.readyState < 2 ||
      video.videoWidth === 0 ||
      video.paused
    ) {
      return;
    }

    if (video.currentTime === this.lastVideoTime) return;
    this.lastVideoTime = video.currentTime;
    const nowMs = performance.now();

    // 1. Mobile phone detection FIRST (so phone blocking face triggers Phone Detected, not No Face)
    let phoneInCurrentFrame = false;
    if (this.objectDetector) {
      try {
        const objRes = this.objectDetector.detectForVideo(video, nowMs);
        const detections = objRes.detections ?? [];

        const phoneDetections = detections.filter((d) =>
          d.categories?.some(
            (c) => c.categoryName?.toLowerCase().includes('phone') && c.score >= 0.27
          )
        );

        if (phoneDetections.length > 0) {
          phoneInCurrentFrame = true;
          this.phoneStreak += 1;
          this.noFaceStreak = 0;
          this.awayStreak = 0;
          if (!this.state.phoneDetected) {
            this.update({ phoneDetected: true });
          }
          // Alert immediately on phone capture
          if (this.phoneStreak >= 1) {
            this.recordViolation(
              'phone_detected',
              'Mobile Phone Detected!',
              'critical',
              'A mobile phone was captured on camera. Please put your phone away immediately.',
              6000
            );
          }
        } else {
          this.phoneStreak = 0;
          if (this.state.phoneDetected) {
            this.update({ phoneDetected: false });
          }
        }

        const personCount = detections.filter((d) =>
          d.categories?.some((c) => c.categoryName?.toLowerCase() === 'person' && c.score >= 0.58)
        ).length;
        if (personCount > 1 && this.multiFaceStreak === 0) {
          this.recordViolation(
            'multiple_faces',
            'Multiple People Detected!',
            'critical',
            'Another person was detected in your camera frame.',
            8000
          );
        }
      } catch {
        // Skip single frame errors
      }
    }

    // 2. Face presence & eye-contact check (skipped if phone already flagged in this frame)
    if (this.faceLandmarker && !phoneInCurrentFrame) {
      try {
        const res = this.faceLandmarker.detectForVideo(video, nowMs);
        const faces = res.faceLandmarks ?? [];
        const faceCount = faces.length;

        if (faceCount === 0) {
          this.noFaceStreak += 1;
          this.awayStreak = 0;
          this.multiFaceStreak = 0;
          if (this.noFaceStreak >= 5) {
            this.update({ faceCount: 0, eyeContactOk: false });
            this.recordViolation(
              'no_face',
              'Face Not Visible!',
              'warning',
              'Your face is not visible in the camera frame. Stay centered on screen.',
              7000
            );
          }
        } else if (faceCount > 1) {
          this.multiFaceStreak += 1;
          this.noFaceStreak = 0;
          if (this.multiFaceStreak >= 2) {
            this.update({ faceCount, eyeContactOk: false });
            this.recordViolation(
              'multiple_faces',
              'Multiple People Detected!',
              'critical',
              `Multiple faces (${faceCount}) detected. Only the candidate may be present.`,
              8000
            );
          }
        } else {
          this.noFaceStreak = 0;
          this.multiFaceStreak = 0;
          const lookingAway = this.isLookingAway(
            faces[0],
            res.faceBlendshapes?.[0]?.categories
          );

          if (lookingAway) {
            this.awayStreak += 1;
            if (this.awayStreak >= 3) {
              this.update({ faceCount: 1, eyeContactOk: false });
              this.recordViolation(
                'looking_away',
                'Eye Contact Lost!',
                'warning',
                'You are looking away from the screen. Please maintain eye contact.',
                6000
              );
            }
          } else {
            this.awayStreak = 0;
            if (!this.state.eyeContactOk || this.state.faceCount !== 1) {
              this.update({ faceCount: 1, eyeContactOk: true });
            }
          }
        }
      } catch {
        // Skip single frame errors
      }
    }
  }

  private isLookingAway(
    landmarks: { x: number; y: number; z: number }[],
    blendshapes?: { categoryName: string; score: number }[]
  ): boolean {
    if (blendshapes && blendshapes.length > 0) {
      const scoreOf = (name: string) =>
        blendshapes.find((b) => b.categoryName === name)?.score ?? 0;

      const horizGaze = Math.max(
        scoreOf('eyeLookOutLeft'),
        scoreOf('eyeLookOutRight'),
        scoreOf('eyeLookInLeft'),
        scoreOf('eyeLookInRight')
      );
      const vertGaze = Math.max(
        scoreOf('eyeLookDownLeft'),
        scoreOf('eyeLookDownRight'),
        scoreOf('eyeLookUpLeft'),
        scoreOf('eyeLookUpRight')
      );
      if (horizGaze > 0.60 || vertGaze > 0.64) {
        return true;
      }
    }

    const nose = landmarks[1];
    const leftCheek = landmarks[234];
    const rightCheek = landmarks[454];
    const forehead = landmarks[10];
    const chin = landmarks[152];

    if (nose && leftCheek && rightCheek && forehead && chin) {
      const faceWidth = Math.abs(rightCheek.x - leftCheek.x);
      const faceHeight = Math.abs(chin.y - forehead.y);
      if (faceWidth > 0.04 && faceHeight > 0.04) {
        const yawRatio = (nose.x - leftCheek.x) / faceWidth;
        const pitchRatio = (nose.y - forehead.y) / faceHeight;
        if (yawRatio < 0.25 || yawRatio > 0.75) return true;
        if (pitchRatio < 0.24 || pitchRatio > 0.73) return true;
      }
    }

    return false;
  }

  private runEnvironmentAudit() {
    if (this.destroyed || this.state.limitExceeded) return;

    // 1. Extended display / external monitor detection
    const isExtended = Boolean((window.screen as any).isExtended);
    if (isExtended && !this.state.externalScreenDetected) {
      this.update({ externalScreenDetected: true });
      this.recordViolation(
        'external_screen',
        'External Screen Detected!',
        'critical',
        'An external monitor or extended display was detected. Disconnect extra screens.',
        15000
      );
    } else if (!isExtended && this.state.externalScreenDetected) {
      this.update({ externalScreenDetected: false });
    }

    // 2. Virtual / screen-capture camera detection
    if (navigator.mediaDevices?.enumerateDevices) {
      navigator.mediaDevices
        .enumerateDevices()
        .then((devices) => {
          if (this.destroyed) return;
          const virtualCam = devices.find(
            (d) => d.kind === 'videoinput' && VIRTUAL_CAM_PATTERN.test(d.label || '')
          );
          if (virtualCam && !this.state.screenShareDetected) {
            this.update({ screenShareDetected: true });
            this.recordViolation(
              'screen_share',
              'Virtual Camera / Screen Capture Detected!',
              'critical',
              `Virtual or screen-capture camera detected (${virtualCam.label}).`,
              20000
            );
          }
        })
        .catch(() => {});
    }

    // 3. New extension script/resource injected AFTER session started
    try {
      const resources = performance.getEntriesByType('resource') as PerformanceResourceTiming[];
      const newExtResource = resources.find(
        (entry) =>
          /^(chrome-extension|moz-extension|safari-extension):\/\//i.test(entry.name) &&
          !this.initialExtResources.has(entry.name) &&
          /\.(js|mjs|html)$/i.test(entry.name.split('?')[0])
      );
      if (newExtResource) {
        this.initialExtResources.add(newExtResource.name);
        this.flagExtension('External browser extension script injected during the interview.');
      }
    } catch {
      // Ignore
    }
  }

  private flagExtension(reason: string) {
    if (!this.state.extensionDetected) {
      this.update({ extensionDetected: true });
    }
    this.recordViolation(
      'extension_detected',
      'Cheating Extension / Overlay Detected!',
      'critical',
      reason,
      12000
    );
  }

  private handleVisibilityChange = () => {
    if (document.hidden) {
      if (this.blurTimer) {
        window.clearTimeout(this.blurTimer);
        this.blurTimer = null;
      }
      this.recordViolation(
        'tab_switch',
        'Tab Switch Detected!',
        'critical',
        'You switched away from the interview tab! Stay on this tab during the interview.',
        4500
      );
    }
  };

  private handleWindowBlur = () => {
    if (Date.now() < this.suppressBlurUntil) return;
    if (this.blurTimer) window.clearTimeout(this.blurTimer);
    // Wait briefly so native browser permission dialogs or quick clicks don't cause false warnings
    this.blurTimer = window.setTimeout(() => {
      if (this.destroyed || document.hidden || Date.now() < this.suppressBlurUntil) return;
      if (!document.hasFocus()) {
        this.recordViolation(
          'tab_switch',
          'Window Switch Detected!',
          'critical',
          'You left the interview window! Switching to another app or window is not allowed.',
          4500
        );
      }
    }, 900);
  };

  private handleWindowFocus = () => {
    if (this.blurTimer) {
      window.clearTimeout(this.blurTimer);
      this.blurTimer = null;
    }
  };

  private handleClipboard = (e: ClipboardEvent) => {
    e.preventDefault();
    this.recordViolation(
      'clipboard_blocked',
      'Copy / Paste Blocked!',
      'warning',
      'Copy, cut, and paste are disabled during proctored interviews.',
      6000
    );
  };

  private handleContextMenu = (e: MouseEvent) => {
    e.preventDefault();
  };

  private handleKeyDown = (e: KeyboardEvent) => {
    const key = e.key.toLowerCase();
    const isDevTools =
      e.key === 'F12' ||
      e.key === 'PrintScreen' ||
      ((e.ctrlKey || e.metaKey) && e.shiftKey && ['i', 'j', 'c'].includes(key)) ||
      ((e.ctrlKey || e.metaKey) && key === 'u');

    if (isDevTools) {
      e.preventDefault();
      this.recordViolation(
        'devtools_shortcut',
        'Restricted Shortcut Blocked!',
        'warning',
        'Developer tools and screenshot shortcuts are blocked during the interview.',
        6000
      );
    }
  };

  private handleFullscreenChange = () => {
    const fs = Boolean(document.fullscreenElement);
    this.update({ isFullscreen: fs });
    if (this.enteredFullscreen && !fs) {
      this.recordViolation(
        'fullscreen_exit',
        'Fullscreen Exited!',
        'warning',
        'You exited fullscreen mode. Please stay in fullscreen during the interview.',
        7000
      );
    }
  };

  private handleResizeOrDeviceChange = () => {
    this.runEnvironmentAudit();
  };

  private setupBrowserGuards() {
    document.addEventListener('visibilitychange', this.handleVisibilityChange);
    window.addEventListener('blur', this.handleWindowBlur);
    window.addEventListener('focus', this.handleWindowFocus);
    window.addEventListener('resize', this.handleResizeOrDeviceChange);
    document.addEventListener('copy', this.handleClipboard);
    document.addEventListener('cut', this.handleClipboard);
    document.addEventListener('paste', this.handleClipboard);
    document.addEventListener('contextmenu', this.handleContextMenu);
    document.addEventListener('keydown', this.handleKeyDown);
    document.addEventListener('fullscreenchange', this.handleFullscreenChange);
    navigator.mediaDevices?.addEventListener?.('devicechange', this.handleResizeOrDeviceChange);

    if (navigator.mediaDevices && typeof navigator.mediaDevices.getDisplayMedia === 'function') {
      this.originalGetDisplayMedia = navigator.mediaDevices.getDisplayMedia.bind(
        navigator.mediaDevices
      );
      navigator.mediaDevices.getDisplayMedia = async (constraints?: MediaStreamConstraints) => {
        this.update({ screenShareDetected: true });
        this.recordViolation(
          'screen_share',
          'External Screen Share Detected!',
          'critical',
          'External screen sharing was triggered during your interview.',
          6000
        );
        return this.originalGetDisplayMedia!(constraints);
      };
    }

    // Watch ONLY for actual browser extension injections / known AI-cheat overlays outside #root
    const rootEl = document.getElementById('root');
    this.mutationObserver = new MutationObserver((mutations) => {
      for (const m of mutations) {
        m.addedNodes.forEach((node) => {
          if (!(node instanceof HTMLElement)) return;
          if (rootEl && rootEl.contains(node)) return;
          const src = node.getAttribute('src') || '';
          const id = node.id || '';
          const cls = typeof node.className === 'string' ? node.className : '';
          const isExtensionNode =
            /^(chrome-extension|moz-extension|safari-extension):\/\//i.test(src) ||
            node.hasAttribute('data-extension-id') ||
            SUSPICIOUS_EXT_PATTERN.test(`${id} ${cls}`);

          if (isExtensionNode) {
            this.flagExtension('Injected browser extension overlay detected on the interview screen.');
          }
        });
      }
    });
    this.mutationObserver.observe(document.documentElement, {
      childList: true,
      subtree: true,
    });
  }

  destroy() {
    this.destroyed = true;
    if (this.visionLoopTimer !== null) window.clearInterval(this.visionLoopTimer);
    if (this.envCheckTimer !== null) window.clearInterval(this.envCheckTimer);
    if (this.blurTimer !== null) window.clearTimeout(this.blurTimer);
    this.mutationObserver?.disconnect();

    document.removeEventListener('visibilitychange', this.handleVisibilityChange);
    window.removeEventListener('blur', this.handleWindowBlur);
    window.removeEventListener('focus', this.handleWindowFocus);
    window.removeEventListener('resize', this.handleResizeOrDeviceChange);
    document.removeEventListener('copy', this.handleClipboard);
    document.removeEventListener('cut', this.handleClipboard);
    document.removeEventListener('paste', this.handleClipboard);
    document.removeEventListener('contextmenu', this.handleContextMenu);
    document.removeEventListener('keydown', this.handleKeyDown);
    document.removeEventListener('fullscreenchange', this.handleFullscreenChange);
    navigator.mediaDevices?.removeEventListener?.('devicechange', this.handleResizeOrDeviceChange);

    if (navigator.mediaDevices && this.originalGetDisplayMedia) {
      navigator.mediaDevices.getDisplayMedia = this.originalGetDisplayMedia;
    }

    try {
      this.faceLandmarker?.close();
      this.objectDetector?.close();
    } catch {
      // Ignore cleanup errors
    }
    this.listeners.clear();
  }
}
