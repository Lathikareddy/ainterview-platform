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
  severity: 'warning' | 'critical';
  message: string;
  spokenMessage: string;
  timestamp: string;
}

export interface ProctorState {
  integrityScore: number;
  visionStatus: 'initializing' | 'active' | 'unavailable';
  eyeContactOk: boolean;
  faceCount: number;
  phoneDetected: boolean;
  externalScreenDetected: boolean;
  screenShareDetected: boolean;
  extensionDetected: boolean;
  isFullscreen: boolean;
  voiceAlertsEnabled: boolean;
  activeWarning: ProctorViolation | null;
  violations: ProctorViolation[];
}

const FACE_MODEL_URL =
  'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task';
const OBJECT_MODEL_URL =
  'https://storage.googleapis.com/mediapipe-models/object_detector/efficientdet_lite0/float16/1/efficientdet_lite0.tflite';

const VIRTUAL_CAM_PATTERN =
  /obs|virtual|screen|capture|manycam|splitcam|droidcam|xsplit|camtwist|ndi|snap camera/i;

export class InterviewProctor {
  private state: ProctorState = {
    integrityScore: 100,
    visionStatus: 'initializing',
    eyeContactOk: true,
    faceCount: 1,
    phoneDetected: false,
    externalScreenDetected: false,
    screenShareDetected: false,
    extensionDetected: false,
    isFullscreen: Boolean(document.fullscreenElement),
    voiceAlertsEnabled: true,
    activeWarning: null,
    violations: [],
  };

  private listeners = new Set<(state: ProctorState) => void>();
  private videoEl: HTMLVideoElement | null = null;
  private faceLandmarker: FaceLandmarker | null = null;
  private objectDetector: ObjectDetector | null = null;
  private visionLoopTimer: number | null = null;
  private envCheckTimer: number | null = null;
  private warningClearTimer: number | null = null;
  private mutationObserver: MutationObserver | null = null;
  private destroyed = false;

  private lastAlertAt: Partial<Record<ViolationType, number>> = {};
  private lastSpokenAt = 0;
  private awayStreak = 0;
  private noFaceStreak = 0;
  private multiFaceStreak = 0;
  private phoneStreak = 0;
  private tickCount = 0;
  private lastVideoTime = -1;
  private enteredFullscreen = false;

  private originalGetDisplayMedia:
    | ((constraints?: MediaStreamConstraints) => Promise<MediaStream>)
    | null = null;

  constructor(private onSpeak?: (text: string) => void) {}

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

  setVoiceAlerts(enabled: boolean) {
    this.update({ voiceAlertsEnabled: enabled });
    if (!enabled && 'speechSynthesis' in window) {
      window.speechSynthesis.cancel();
    }
  }

  async toggleFullscreen() {
    try {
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

  private speakWarning(text: string) {
    if (!this.state.voiceAlertsEnabled || this.destroyed) return;
    const now = Date.now();
    if (now - this.lastSpokenAt < 4500) return;
    this.lastSpokenAt = now;

    if (this.onSpeak) {
      this.onSpeak(text);
      return;
    }
    if ('speechSynthesis' in window) {
      try {
        window.speechSynthesis.cancel();
        const utter = new SpeechSynthesisUtterance(text);
        utter.rate = 1.05;
        utter.pitch = 1.0;
        utter.lang = 'en-US';
        window.speechSynthesis.speak(utter);
      } catch {
        // Ignore speech synthesis errors
      }
    }
  }

  private recordViolation(
    type: ViolationType,
    severity: 'warning' | 'critical',
    message: string,
    spokenMessage: string,
    cooldownMs = 7000
  ) {
    if (this.destroyed) return;
    const now = Date.now();
    const prev = this.lastAlertAt[type] ?? 0;
    if (now - prev < cooldownMs) return;
    this.lastAlertAt[type] = now;

    const violation: ProctorViolation = {
      id: `${type}-${now}`,
      type,
      severity,
      message,
      spokenMessage,
      timestamp: new Date().toLocaleTimeString([], {
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
      }),
    };

    const penalty = severity === 'critical' ? 12 : 6;
    const nextScore = Math.max(0, this.state.integrityScore - penalty);

    this.update({
      integrityScore: nextScore,
      activeWarning: violation,
      violations: [violation, ...this.state.violations].slice(0, 30),
    });

    this.speakWarning(spokenMessage);

    if (this.warningClearTimer) window.clearTimeout(this.warningClearTimer);
    this.warningClearTimer = window.setTimeout(() => {
      if (this.state.activeWarning?.id === violation.id) {
        this.update({ activeWarning: null });
      }
    }, 6500);
  }

  start() {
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
    try {
      const vision = await FilesetResolver.forVisionTasks();
      if (this.destroyed) return;

      const [faceRes, objRes] = await Promise.allSettled([
        FaceLandmarker.createFromOptions(vision, {
          baseOptions: { modelAssetPath: FACE_MODEL_URL, delegate: 'GPU' },
          outputFaceBlendshapes: true,
          runningMode: 'VIDEO',
          numFaces: 3,
        }),
        ObjectDetector.createFromOptions(vision, {
          baseOptions: { modelAssetPath: OBJECT_MODEL_URL, delegate: 'GPU' },
          scoreThreshold: 0.42,
          maxResults: 8,
          runningMode: 'VIDEO',
          categoryAllowlist: ['cell phone', 'person'],
        }),
      ]);

      if (this.destroyed) {
        if (faceRes.status === 'fulfilled') faceRes.value.close();
        if (objRes.status === 'fulfilled') objRes.value.close();
        return;
      }

      this.faceLandmarker = faceRes.status === 'fulfilled' ? faceRes.value : null;
      this.objectDetector = objRes.status === 'fulfilled' ? objRes.value : null;

      if (this.faceLandmarker || this.objectDetector) {
        this.update({ visionStatus: 'active' });
      } else {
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
      !video ||
      video.readyState < 2 ||
      video.videoWidth === 0 ||
      video.paused
    ) {
      return;
    }

    if (video.currentTime === this.lastVideoTime) return;
    this.lastVideoTime = video.currentTime;
    this.tickCount += 1;
    const nowMs = performance.now();

    // 1. Face presence & eye-contact check (every tick ~350ms)
    if (this.faceLandmarker) {
      try {
        const res = this.faceLandmarker.detectForVideo(video, nowMs);
        const faces = res.faceLandmarks ?? [];
        const faceCount = faces.length;

        if (faceCount === 0) {
          this.noFaceStreak += 1;
          this.awayStreak = 0;
          this.multiFaceStreak = 0;
          if (this.noFaceStreak >= 4) {
            this.update({ faceCount: 0, eyeContactOk: false });
            this.recordViolation(
              'no_face',
              'warning',
              'Face not visible in camera. Stay centered in front of the screen.',
              'Warning. Your face is not visible. Please stay in front of the camera.'
            );
          }
        } else if (faceCount > 1) {
          this.multiFaceStreak += 1;
          this.noFaceStreak = 0;
          if (this.multiFaceStreak >= 2) {
            this.update({ faceCount, eyeContactOk: false });
            this.recordViolation(
              'multiple_faces',
              'critical',
              `Multiple people (${faceCount}) detected in camera frame.`,
              'Warning. Multiple people detected in your camera frame.'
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
                'warning',
                'Looking away detected! Please maintain eye contact with the screen.',
                'Warning. You are looking away. Please maintain eye contact with the screen.',
                6500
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

    // 2. Mobile phone & multi-person object detection (every 2nd tick ~700ms)
    if (this.objectDetector && this.tickCount % 2 === 0) {
      try {
        const objRes = this.objectDetector.detectForVideo(video, nowMs);
        const detections = objRes.detections ?? [];

        const phoneDetections = detections.filter((d) =>
          d.categories?.some(
            (c) => c.categoryName?.toLowerCase() === 'cell phone' && c.score >= 0.42
          )
        );
        const maxPhoneScore = phoneDetections.reduce((max, d) => {
          const s = d.categories?.[0]?.score ?? 0;
          return Math.max(max, s);
        }, 0);

        if (phoneDetections.length > 0) {
          this.phoneStreak += maxPhoneScore >= 0.62 ? 2 : 1;
          if (this.phoneStreak >= 2) {
            this.update({ phoneDetected: true });
            this.recordViolation(
              'phone_detected',
              'critical',
              'Mobile phone detected in frame! Using a phone is not allowed.',
              'Warning. Mobile phone detected. Please put away your phone immediately.',
              7500
            );
          }
        } else {
          this.phoneStreak = 0;
          if (this.state.phoneDetected) {
            this.update({ phoneDetected: false });
          }
        }

        const personCount = detections.filter((d) =>
          d.categories?.some((c) => c.categoryName?.toLowerCase() === 'person' && c.score >= 0.55)
        ).length;
        if (personCount > 1 && this.multiFaceStreak === 0) {
          this.recordViolation(
            'multiple_faces',
            'critical',
            'Another person detected near your workspace.',
            'Warning. Multiple people detected in your workspace.',
            10000
          );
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
    // A. Eye gaze blendshape check (detects iris glancing left/right/down/up)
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
      if (horizGaze > 0.58 || vertGaze > 0.62) {
        return true;
      }
    }

    // B. Head pose ratio check using facial landmarks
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
        if (yawRatio < 0.27 || yawRatio > 0.73) return true;
        if (pitchRatio < 0.25 || pitchRatio > 0.72) return true;
      }
    }

    return false;
  }

  private runEnvironmentAudit() {
    if (this.destroyed) return;

    // 1. Extended display / external monitor detection
    const isExtended = Boolean((window.screen as any).isExtended);
    if (isExtended && !this.state.externalScreenDetected) {
      this.update({ externalScreenDetected: true });
      this.recordViolation(
        'external_screen',
        'critical',
        'External monitor or extended screen detected! Use only a single display.',
        'Warning. External screen or second monitor detected. Please use only one display.',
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
          if (virtualCam) {
            this.update({ screenShareDetected: true });
            this.recordViolation(
              'screen_share',
              'critical',
              `Virtual camera or screen-capture source detected (${virtualCam.label}).`,
              'Warning. Virtual camera or external screen capture device detected.',
              20000
            );
          }
        })
        .catch(() => {});
    }

    // 3. Extension script/resource injection scan
    try {
      const resources = performance.getEntriesByType('resource') as PerformanceResourceTiming[];
      const extResource = resources.find((entry) =>
        /^(chrome-extension|moz-extension|safari-extension):\/\//i.test(entry.name)
      );
      if (extResource) {
        this.flagExtension('Browser extension script injected into the interview page.');
      }
    } catch {
      // Ignore performance entry restrictions
    }
  }

  private flagExtension(reason: string) {
    if (!this.state.extensionDetected) {
      this.update({ extensionDetected: true });
    }
    this.recordViolation(
      'extension_detected',
      'critical',
      reason,
      'Warning. External browser extension or overlay detected. Please disable extensions during the interview.',
      15000
    );
  }

  private handleVisibilityChange = () => {
    if (document.hidden) {
      this.recordViolation(
        'tab_switch',
        'warning',
        'Tab switch or window minimized! Stay on the interview tab.',
        'Warning. Tab switching detected. Please stay on the interview screen.',
        5000
      );
    }
  };

  private handleWindowBlur = () => {
    this.recordViolation(
      'tab_switch',
      'warning',
      'Window focus lost! Do not switch to another window or extension popup.',
      'Warning. Window focus lost. Please return to the interview window.',
      5000
    );
  };

  private handleClipboard = (e: ClipboardEvent) => {
    e.preventDefault();
    this.recordViolation(
      'clipboard_blocked',
      'warning',
      'Copy, cut, and paste are disabled during proctored interviews.',
      'Warning. Copy and paste is disabled during the interview.',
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
        'warning',
        'Developer tools and screenshot shortcuts are blocked during the interview.',
        'Warning. Restricted keyboard shortcut detected.',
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
        'warning',
        'Fullscreen mode exited! Keep fullscreen active during the interview.',
        'Warning. You exited fullscreen mode.',
        8000
      );
    }
  };

  private handleResizeOrDeviceChange = () => {
    this.runEnvironmentAudit();
  };

  private setupBrowserGuards() {
    document.addEventListener('visibilitychange', this.handleVisibilityChange);
    window.addEventListener('blur', this.handleWindowBlur);
    window.addEventListener('resize', this.handleResizeOrDeviceChange);
    document.addEventListener('copy', this.handleClipboard);
    document.addEventListener('cut', this.handleClipboard);
    document.addEventListener('paste', this.handleClipboard);
    document.addEventListener('contextmenu', this.handleContextMenu);
    document.addEventListener('keydown', this.handleKeyDown);
    document.addEventListener('fullscreenchange', this.handleFullscreenChange);
    navigator.mediaDevices?.addEventListener?.('devicechange', this.handleResizeOrDeviceChange);

    // Guard against getDisplayMedia screen sharing invoked during session
    if (navigator.mediaDevices && typeof navigator.mediaDevices.getDisplayMedia === 'function') {
      this.originalGetDisplayMedia = navigator.mediaDevices.getDisplayMedia.bind(
        navigator.mediaDevices
      );
      navigator.mediaDevices.getDisplayMedia = async (constraints?: MediaStreamConstraints) => {
        this.update({ screenShareDetected: true });
        this.recordViolation(
          'screen_share',
          'critical',
          'External screen sharing attempt detected and flagged!',
          'Warning. External screen sharing detected during your interview.',
          6000
        );
        return this.originalGetDisplayMedia!(constraints);
      };
    }

    // Watch for extension-injected DOM overlays / iframes outside #root
    const rootEl = document.getElementById('root');
    this.mutationObserver = new MutationObserver((mutations) => {
      for (const m of mutations) {
        m.addedNodes.forEach((node) => {
          if (!(node instanceof HTMLElement)) return;
          if (rootEl && rootEl.contains(node)) return;
          const tag = node.tagName.toLowerCase();
          const src = node.getAttribute('src') || '';
          const id = node.id || '';
          const cls = typeof node.className === 'string' ? node.className : '';
          const isExtensionNode =
            /^(chrome-extension|moz-extension|safari-extension):\/\//i.test(src) ||
            Boolean(node.shadowRoot) ||
            /copilot|assistant|cheating|overlay|grammarly|chatgpt|claude|gemini/i.test(
              `${id} ${cls}`
            ) ||
            tag === 'iframe';

          if (isExtensionNode) {
            this.flagExtension('Injected browser extension overlay or iframe detected.');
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
    if (this.warningClearTimer !== null) window.clearTimeout(this.warningClearTimer);
    this.mutationObserver?.disconnect();

    document.removeEventListener('visibilitychange', this.handleVisibilityChange);
    window.removeEventListener('blur', this.handleWindowBlur);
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
