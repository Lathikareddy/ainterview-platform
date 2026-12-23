import React, { useState } from 'react';
import { AnimatePresence, motion } from 'framer-motion';
import {
  Shield,
  ShieldAlert,
  Eye,
  EyeOff,
  Smartphone,
  Monitor,
  Volume2,
  VolumeX,
  Maximize2,
  Minimize2,
  ChevronDown,
  ChevronUp,
} from 'lucide-react';
import { ProctorState } from '../utils/interviewProctor';

interface ProctorMonitorProps {
  proctor: ProctorState;
  onToggleVoiceAlerts: () => void;
  onToggleFullscreen: () => void;
}

export const ProctorMonitor: React.FC<ProctorMonitorProps> = ({
  proctor,
  onToggleVoiceAlerts,
  onToggleFullscreen,
}) => {
  const [showLog, setShowLog] = useState(false);

  const scoreColor =
    proctor.integrityScore >= 85
      ? 'text-emerald-400 border-emerald-500/40 bg-emerald-500/10'
      : proctor.integrityScore >= 60
        ? 'text-amber-400 border-amber-500/40 bg-amber-500/10'
        : 'text-rose-400 border-rose-500/40 bg-rose-500/10';

  const screenOrExtFlagged =
    proctor.externalScreenDetected || proctor.screenShareDetected || proctor.extensionDetected;

  return (
    <div className="space-y-2.5">
      {/* Compact Security Status Strip */}
      <div className="bg-slate-800/90 border border-slate-700 rounded-2xl px-3.5 py-2.5 flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          {/* Integrity Score */}
          <div className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg border text-xs font-bold ${scoreColor}`}>
            {proctor.integrityScore >= 85 ? (
              <Shield className="w-3.5 h-3.5" />
            ) : (
              <ShieldAlert className="w-3.5 h-3.5 animate-pulse" />
            )}
            <span>Integrity {proctor.integrityScore}%</span>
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
                  ? 'Camera Guards Only'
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
            onClick={onToggleVoiceAlerts}
            title={proctor.voiceAlertsEnabled ? 'Mute spoken warnings' : 'Enable spoken warnings'}
            className="p-1.5 rounded-lg bg-slate-900/80 border border-slate-700 text-slate-300 hover:text-white hover:border-slate-500 transition-colors">
            {proctor.voiceAlertsEnabled ? (
              <Volume2 className="w-3.5 h-3.5 text-indigo-400" />
            ) : (
              <VolumeX className="w-3.5 h-3.5 text-slate-500" />
            )}
          </button>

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
              <span>{proctor.violations.length} Alert{proctor.violations.length > 1 ? 's' : ''}</span>
              {showLog ? <ChevronUp className="w-3 h-3" /> : <ChevronDown className="w-3 h-3" />}
            </button>
          )}
        </div>
      </div>

      {/* Active Live Warning Banner */}
      <AnimatePresence>
        {proctor.activeWarning && (
          <motion.div
            key={proctor.activeWarning.id}
            initial={{ opacity: 0, y: -8, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: -6 }}
            className={`rounded-2xl px-4 py-3 border flex items-center gap-3 shadow-lg ${
              proctor.activeWarning.severity === 'critical'
                ? 'bg-rose-950/90 border-rose-500 text-rose-100'
                : 'bg-amber-950/90 border-amber-500 text-amber-100'
            }`}>
            <ShieldAlert
              className={`w-5 h-5 flex-shrink-0 ${
                proctor.activeWarning.severity === 'critical' ? 'text-rose-400' : 'text-amber-400'
              }`}
            />
            <div className="flex-1 min-w-0">
              <p className="text-xs font-bold uppercase tracking-wider opacity-80">
                Security Warning • {proctor.activeWarning.timestamp}
              </p>
              <p className="text-sm font-medium">{proctor.activeWarning.message}</p>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Collapsible Violation History Log */}
      <AnimatePresence>
        {showLog && proctor.violations.length > 0 && (
          <motion.div
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: 'auto' }}
            exit={{ opacity: 0, height: 0 }}
            className="bg-slate-800/80 border border-slate-700 rounded-2xl p-3 space-y-1.5 max-h-44 overflow-y-auto">
            <p className="text-[11px] font-semibold uppercase tracking-wider text-slate-400 px-1">
              Proctoring Event Log
            </p>
            {proctor.violations.map((v) => (
              <div
                key={v.id}
                className="flex items-start justify-between gap-2 text-xs px-2.5 py-1.5 rounded-lg bg-slate-900/70 border border-slate-700/70">
                <span className={v.severity === 'critical' ? 'text-rose-300' : 'text-amber-300'}>
                  {v.message}
                </span>
                <span className="text-slate-500 font-mono flex-shrink-0">{v.timestamp}</span>
              </div>
            ))}
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};
