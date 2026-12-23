import React, { useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  Shield,
  ShieldAlert,
  Eye,
  EyeOff,
  Smartphone,
  Monitor,
  Maximize2,
  Minimize2,
  ChevronDown,
  ChevronUp,
  AlertTriangle,
  LogOut,
  X,
} from 'lucide-react';
import { ProctorState } from '../utils/interviewProctor';

interface ProctorMonitorProps {
  proctor: ProctorState;
  onToggleFullscreen: () => void;
  onDismissWarning: () => void;
}

export const ProctorMonitor: React.FC<ProctorMonitorProps> = ({
  proctor,
  onToggleFullscreen,
  onDismissWarning,
}) => {
  const [showLog, setShowLog] = useState(false);

  const scoreColor =
    proctor.integrityScore >= 75
      ? 'text-emerald-400 border-emerald-500/40 bg-emerald-500/10'
      : proctor.integrityScore >= 45
        ? 'text-amber-400 border-amber-500/40 bg-amber-500/10'
        : 'text-rose-400 border-rose-500/40 bg-rose-500/10';

  const warningBadgeColor =
    proctor.warningCount === 0
      ? 'text-slate-300 border-slate-700 bg-slate-900/60'
      : proctor.warningCount >= proctor.maxWarnings - 1
        ? 'text-rose-300 border-rose-500 bg-rose-950/70 animate-pulse'
        : 'text-amber-300 border-amber-600 bg-amber-950/60';

  const screenOrExtFlagged =
    proctor.externalScreenDetected || proctor.screenShareDetected || proctor.extensionDetected;

  const isFinalWarning =
    proctor.activeWarning &&
    proctor.activeWarning.warningNumber === proctor.maxWarnings - 1 &&
    !proctor.limitExceeded;

  return (
    <div className="space-y-2.5">
      {/* Compact Security Status Strip */}
      <div className="bg-slate-800/90 border border-slate-700 rounded-2xl px-3.5 py-2.5 flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          {/* Integrity Score */}
          <div className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg border text-xs font-bold ${scoreColor}`}>
            {proctor.integrityScore >= 75 ? (
              <Shield className="w-3.5 h-3.5" />
            ) : (
              <ShieldAlert className="w-3.5 h-3.5 animate-pulse" />
            )}
            <span>Integrity {proctor.integrityScore}%</span>
          </div>

          {/* Warning Limit Counter */}
          <div className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg border text-xs font-bold ${warningBadgeColor}`}>
            <AlertTriangle className="w-3.5 h-3.5" />
            <span>
              Warnings {proctor.warningCount}/{proctor.maxWarnings}
            </span>
          </div>

          {/* Eye Contact Pill */}
          <div
            className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium border ${
              proctor.visionStatus === 'initializing'
                ? 'text-slate-300 border-slate-600 bg-slate-700/50'
                : proctor.eyeContactOk && proctor.faceCount === 1
                  ? 'text-emerald-300 border-emerald-700/60 bg-emerald-950/40'
                  : 'text-amber-300 border-amber-600 bg-amber-950/50 animate-pulse'
            }`}>
            {proctor.eyeContactOk ? <Eye className="w-3.5 h-3.5" /> : <EyeOff className="w-3.5 h-3.5" />}
            <span>
              {proctor.visionStatus === 'initializing'
                ? 'AI Vision Loading'
                : proctor.visionStatus === 'unavailable'
                  ? 'Browser Guards Active'
                  : proctor.faceCount === 0
                    ? 'No Face'
                    : proctor.faceCount > 1
                      ? `${proctor.faceCount} Faces`
                      : proctor.eyeContactOk
                        ? 'Eye Contact OK'
                        : 'Looking Away'}
            </span>
          </div>

          {/* Phone Detection Pill */}
          <div
            className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium border ${
              proctor.phoneDetected
                ? 'text-rose-300 border-rose-500 bg-rose-950/70 animate-pulse'
                : 'text-slate-300 border-slate-700 bg-slate-900/50'
            }`}>
            <Smartphone className="w-3.5 h-3.5" />
            <span>{proctor.phoneDetected ? 'Phone Detected!' : 'No Phone'}</span>
          </div>

          {/* Screen / Extension Guard Pill */}
          <div
            className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium border ${
              screenOrExtFlagged
                ? 'text-rose-300 border-rose-500 bg-rose-950/70 animate-pulse'
                : 'text-slate-300 border-slate-700 bg-slate-900/50'
            }`}>
            <Monitor className="w-3.5 h-3.5" />
            <span>{screenOrExtFlagged ? 'Screen/Ext Alert' : 'Screen Secure'}</span>
          </div>
        </div>

        {/* Controls */}
        <div className="flex items-center gap-1.5">
          <button
            type="button"
            onClick={onToggleFullscreen}
            title={proctor.isFullscreen ? 'Exit fullscreen' : 'Lock fullscreen'}
            className="p-1.5 rounded-lg bg-slate-900/80 border border-slate-700 text-slate-300 hover:text-white hover:border-slate-500 transition-colors">
            {proctor.isFullscreen ? (
              <Minimize2 className="w-3.5 h-3.5 text-emerald-400" />
            ) : (
              <Maximize2 className="w-3.5 h-3.5" />
            )}
          </button>

          {proctor.violations.length > 0 && (
            <button
              type="button"
              onClick={() => setShowLog((v) => !v)}
              className="flex items-center gap-1 px-2 py-1 rounded-lg bg-rose-950/60 border border-rose-700/70 text-rose-300 text-xs font-semibold hover:bg-rose-900/60 transition-colors">
              <span>Log ({proctor.violations.length})</span>
              {showLog ? <ChevronUp className="w-3 h-3" /> : <ChevronDown className="w-3 h-3" />}
            </button>
          )}
        </div>
      </div>

      {/* Collapsible Violation History Log */}
      <AnimatePresence>
        {showLog && proctor.violations.length > 0 && (
          <motion.div
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: 'auto' }}
            exit={{ opacity: 0, height: 0 }}
            className="bg-slate-800/80 border border-slate-700 rounded-2xl p-3 space-y-1.5 max-h-44 overflow-y-auto">
            <p className="text-[11px] font-semibold uppercase tracking-wider text-slate-400 px-1">
              Proctoring Event Log ({proctor.warningCount} / {proctor.maxWarnings} Warnings)
            </p>
            {proctor.violations.map((v) => (
              <div
                key={v.id}
                className="flex items-start justify-between gap-2 text-xs px-2.5 py-1.5 rounded-lg bg-slate-900/70 border border-slate-700/70">
                <span className={v.severity === 'critical' ? 'text-rose-300' : 'text-amber-300'}>
                  <strong>#{v.warningNumber}:</strong> {v.title} — {v.message}
                </span>
                <span className="text-slate-500 font-mono flex-shrink-0">{v.timestamp}</span>
              </div>
            ))}
          </motion.div>
        )}
      </AnimatePresence>

      {/* On-Screen Popup Warning Modal (Silent, Visual-Only) */}
      <AnimatePresence>
        {proctor.activeWarning && (
          <motion.div
            key={proctor.activeWarning.id}
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-50 bg-slate-950/75 backdrop-blur-sm flex items-center justify-center p-4">
            <motion.div
              initial={{ scale: 0.9, y: 16 }}
              animate={{ scale: 1, y: 0 }}
              exit={{ scale: 0.92, y: 12 }}
              className={`w-full max-w-md rounded-3xl p-6 border-2 shadow-2xl ${
                proctor.limitExceeded
                  ? 'bg-rose-950 border-rose-500 text-white'
                  : proctor.activeWarning.severity === 'critical'
                    ? 'bg-slate-900 border-rose-500 text-white'
                    : 'bg-slate-900 border-amber-500 text-white'
              }`}>
              <div className="flex items-start justify-between gap-3 mb-4">
                <div className="flex items-center gap-3">
                  <div
                    className={`w-12 h-12 rounded-2xl flex items-center justify-center flex-shrink-0 ${
                      proctor.limitExceeded || proctor.activeWarning.severity === 'critical'
                        ? 'bg-rose-500/20 text-rose-400'
                        : 'bg-amber-500/20 text-amber-400'
                    }`}>
                    {proctor.limitExceeded ? (
                      <LogOut className="w-6 h-6" />
                    ) : (
                      <ShieldAlert className="w-6 h-6" />
                    )}
                  </div>
                  <div>
                    <span
                      className={`inline-block text-xs font-extrabold uppercase tracking-wider px-2.5 py-0.5 rounded-full mb-1 ${
                        proctor.limitExceeded
                          ? 'bg-rose-600 text-white'
                          : isFinalWarning
                            ? 'bg-rose-500/20 text-rose-300 border border-rose-500/50'
                            : 'bg-amber-500/20 text-amber-300 border border-amber-500/50'
                      }`}>
                      {proctor.limitExceeded
                        ? `Limit Reached (${proctor.warningCount}/${proctor.maxWarnings})`
                        : isFinalWarning
                          ? `Final Warning (${proctor.warningCount}/${proctor.maxWarnings})`
                          : `Warning ${proctor.warningCount} of ${proctor.maxWarnings}`}
                    </span>
                    <h3 className="text-lg font-bold leading-tight">
                      {proctor.limitExceeded
                        ? 'Interview Terminated — Logging Out'
                        : proctor.activeWarning.title}
                    </h3>
                  </div>
                </div>
                {!proctor.limitExceeded && (
                  <button
                    type="button"
                    onClick={onDismissWarning}
                    aria-label="Close warning"
                    className="p-1.5 rounded-xl bg-slate-800 text-slate-400 hover:text-white transition-colors">
                    <X className="w-4 h-4" />
                  </button>
                )}
              </div>

              <p className="text-sm text-slate-200 leading-relaxed mb-4">
                {proctor.limitExceeded
                  ? `You reached the maximum limit of ${proctor.maxWarnings} security warnings. For exam integrity, your session has been ended and you are being logged out.`
                  : proctor.activeWarning.message}
              </p>

              {/* Progress bar toward warning limit */}
              <div className="mb-4">
                <div className="flex justify-between text-xs text-slate-400 mb-1.5">
                  <span>Security Warnings Used</span>
                  <span className="font-bold text-white">
                    {proctor.warningCount} / {proctor.maxWarnings}
                  </span>
                </div>
                <div className="h-2 bg-slate-800 rounded-full overflow-hidden">
                  <div
                    className={`h-full rounded-full transition-all duration-300 ${
                      proctor.warningCount >= proctor.maxWarnings - 1 ? 'bg-rose-500' : 'bg-amber-500'
                    }`}
                    style={{
                      width: `${Math.min(100, (proctor.warningCount / proctor.maxWarnings) * 100)}%`,
                    }}
                  />
                </div>
              </div>

              {isFinalWarning && (
                <div className="mb-4 p-3 rounded-xl bg-rose-950/70 border border-rose-500/60 text-xs text-rose-200 font-semibold">
                  Final warning: 1 more violation will automatically end the interview and log you out.
                </div>
              )}

              {!proctor.limitExceeded && (
                <button
                  type="button"
                  onClick={onDismissWarning}
                  className="w-full py-3 rounded-xl bg-indigo-600 hover:bg-indigo-500 text-white font-semibold text-sm transition-colors">
                  I Understand — Resume Interview
                </button>
              )}
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};
