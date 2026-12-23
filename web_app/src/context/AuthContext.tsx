import React, { createContext, useContext, useEffect, useState } from 'react';
import {
  onAuthStateChanged,
  signInWithPopup,
  signInWithEmailAndPassword,
  createUserWithEmailAndPassword,
  signOut,
  updateProfile as firebaseUpdateProfile,
  User as FirebaseUser,
} from 'firebase/auth';
import { doc, setDoc, getDoc, updateDoc, serverTimestamp, onSnapshot } from 'firebase/firestore';
import { auth, db, googleProvider } from '../firebase';
import store from '../utils/realtime';

// ─── Types ────────────────────────────────────────────────────────────────────
export interface UserProfile {
  id: string;
  email: string;
  name: string;
  picture: string;
  setupComplete?: boolean;
  role?: string;
  targetRole?: string;
  targetCompany?: string;
  provider?: 'google' | 'password';
  createdAt?: string;
  progress?: any;
}

interface AuthContextType {
  user: UserProfile | null;
  firebaseUser: FirebaseUser | null;
  isLoading: boolean;
  loginWithGoogle: () => Promise<{ success: boolean; error?: string }>;
  loginWithPassword: (email: string, password: string) => Promise<{ success: boolean; error?: string }>;
  registerWithPassword: (email: string, password: string, name: string) => Promise<{ success: boolean; error?: string }>;
  logout: () => Promise<void>;
  updateProfile: (updates: Partial<UserProfile>) => Promise<void>;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

// ─── Check if Firebase is properly configured ────────────────────────────────
function isFirebaseConfigured(): boolean {
  const key = import.meta.env.VITE_FIREBASE_API_KEY;
  if (!key || key.trim() === '') return false;
  // Reject placeholder / test / CI values — these cause Firebase to hang indefinitely
  const lk = key.toLowerCase();
  if (lk === 'your_api_key_here' || lk === 'placeholder' || lk === 'test' ||
      lk === 'demo' || lk.startsWith('000') || lk === 'null' || lk === 'undefined') {
    return false;
  }
  // Real Firebase API keys start with "AIza"
  return key.startsWith('AIza');
}

// Helper to prevent Firestore from hanging indefinitely if offline/unreachable
function withTimeout<T>(promise: Promise<T>, ms: number = 2500): Promise<T> {
  return Promise.race([
    promise,
    new Promise<never>((_, reject) => setTimeout(() => reject(new Error('Firestore timeout')), ms))
  ]);
}

// ─── Firestore helpers ────────────────────────────────────────────────────────
async function upsertUserInFirestore(fbUser: FirebaseUser, extra: Partial<UserProfile> = {}) {
  const ref = doc(db, 'users', fbUser.uid);
  try {
    const snap = await withTimeout(getDoc(ref), 2500);
    if (!snap.exists()) {
      await withTimeout(setDoc(ref, {
        id: fbUser.uid,
        email: fbUser.email ?? '',
        name: fbUser.displayName ?? extra.name ?? '',
        picture: fbUser.photoURL ?? `https://api.dicebear.com/7.x/avataaars/svg?seed=${fbUser.email}`,
        role: 'Software Engineer',
        targetRole: 'Senior Engineer',
        targetCompany: 'Your Target',
        provider: extra.provider ?? 'password',
        createdAt: new Date().toISOString(),
        lastLogin: serverTimestamp(),
      }), 2500);
    } else {
      await withTimeout(updateDoc(ref, { lastLogin: serverTimestamp() }), 2500);
    }
    const latest = await withTimeout(getDoc(ref), 2500);
    return latest.data() as UserProfile;
  } catch (err) {
    console.warn('upsertUserInFirestore failed (offline/timeout):', err);
    throw err; // bubble up to trigger fallback
  }
}

function mapFirebaseUser(fbUser: FirebaseUser, firestoreData?: UserProfile): UserProfile {
  return {
    id: fbUser.uid,
    email: fbUser.email ?? '',
    name: fbUser.displayName ?? firestoreData?.name ?? '',
    picture: fbUser.photoURL ?? firestoreData?.picture ?? `https://api.dicebear.com/7.x/avataaars/svg?seed=${fbUser.email}`,
    role: firestoreData?.role ?? 'Software Engineer',
    targetRole: firestoreData?.targetRole ?? 'Senior Engineer',
    targetCompany: firestoreData?.targetCompany ?? 'Your Target',
    provider: firestoreData?.provider ?? 'password',
    createdAt: firestoreData?.createdAt,
    progress: firestoreData?.progress,
    setupComplete: firestoreData?.setupComplete,
  };
}

function friendlyError(code: string): string {
  switch (code) {
    case 'auth/invalid-email':          return 'Invalid email address.';
    case 'auth/user-disabled':          return 'This account has been disabled.';
    case 'auth/user-not-found':         return 'No account found with this email.';
    case 'auth/wrong-password':         return 'Incorrect password. Please try again.';
    case 'auth/email-already-in-use':   return 'Email already registered. Please sign in instead.';
    case 'auth/weak-password':          return 'Password must be at least 6 characters.';
    case 'auth/popup-closed-by-user':   return 'Sign-in cancelled. Please try again.';
    case 'auth/popup-blocked':          return 'Popup was blocked. Please allow popups for this site.';
    case 'auth/cancelled-popup-request': return 'Sign-in cancelled. Please try again.';
    case 'auth/network-request-failed': return 'Network error. Please check your connection.';
    case 'auth/too-many-requests':      return 'Too many attempts. Please wait and try again.';
    case 'auth/invalid-credential':     return 'Incorrect email or password.';
    case 'auth/invalid-api-key':        return '⚠️ Firebase API key is invalid. Please check your .env.local file.';
    case 'auth/unauthorized-domain':  return `Domain "${window.location.hostname}" is not authorized in Firebase Auth. Add it under Firebase Console → Authentication → Settings → Authorized domains.`;
    case 'auth/operation-not-allowed':  return '⚠️ This sign-in method is not enabled. Go to Firebase Console → Authentication → Sign-in method and enable Email/Password and Google.';
    default: return `Authentication failed (${code}). Please try again.`;
  }
}

// ─── Provider ─────────────────────────────────────────────────────────────────
export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [user, setUser] = useState<UserProfile | null>(null);
  const [firebaseUser, setFirebaseUser] = useState<FirebaseUser | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  // Listen to Firebase Auth state
  useEffect(() => {
    if (!isFirebaseConfigured()) {
      setIsLoading(false);
      return;
    }
    let unsubscribeDoc: (() => void) | null = null;
    const unsubAuth = onAuthStateChanged(auth, async (fbUser) => {
      if (unsubscribeDoc) {
        unsubscribeDoc();
        unsubscribeDoc = null;
      }
      if (fbUser) {
        // 1. Immediately log the user in using their Firebase Auth profile so UI resolves instantly
        const basicProfile = mapFirebaseUser(fbUser);
        setFirebaseUser(fbUser);
        setUser(basicProfile);
        localStorage.setItem('userProfile', JSON.stringify(basicProfile));
        setIsLoading(false);

        // 2. Listen to the full Firestore document/progress in real-time
        try {
          const ref = doc(db, 'users', fbUser.uid);
          unsubscribeDoc = onSnapshot(ref, (snap) => {
            if (snap.exists()) {
              const firestoreData = snap.data() as UserProfile;
              const updatedProfile = mapFirebaseUser(fbUser, firestoreData);
              setUser(updatedProfile);
              localStorage.setItem('userProfile', JSON.stringify(updatedProfile));
              localStorage.setItem('setupComplete', 'true');
              if (firestoreData.progress) {
                localStorage.setItem('appRealtimeState', JSON.stringify(firestoreData.progress));
                store.reloadFromStorage();
              }
            }
          }, (err) => {
            console.warn('Firestore real-time sync failed:', err);
          });
        } catch (e) {
          console.warn('Firestore subscription setup failed:', e);
        }
      } else {
        setFirebaseUser(null);
        setUser(null);
        localStorage.removeItem('userProfile');
        setIsLoading(false);
      }
    });
    return () => {
      unsubAuth();
      if (unsubscribeDoc) unsubscribeDoc();
    };
  }, []);

  // ── Google Sign-In ──────────────────────────────────────────────────────────
  const loginWithGoogle = async (): Promise<{ success: boolean; error?: string }> => {
    if (!isFirebaseConfigured()) {
      return {
        success: false,
        error: '⚠️ Firebase is not configured. Please add your real Firebase credentials to .env.local and restart the dev server.',
      };
    }
    try {
      // signInWithPopup opens the Google account picker (forced by prompt: select_account in firebase.ts)
      const result = await signInWithPopup(auth, googleProvider);
      try {
        // Try to save to Firestore (may fail if Firestore rules are strict or not set up)
        const firestoreData = await upsertUserInFirestore(result.user, { provider: 'google' });
        const profile = mapFirebaseUser(result.user, firestoreData);
        setFirebaseUser(result.user);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('setupComplete', 'true');
        if (firestoreData && firestoreData.progress) {
          localStorage.setItem('appRealtimeState', JSON.stringify(firestoreData.progress));
          store.reloadFromStorage();
        }
      } catch (fsErr) {
        console.warn('Firestore write failed (check rules), using Firebase Auth data only:', fsErr);
        // Still succeed — use just Firebase Auth data
        const profile = mapFirebaseUser(result.user);
        setFirebaseUser(result.user);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('setupComplete', 'true');
      }
      return { success: true };
    } catch (e: any) {
      console.error('Google Sign-In error:', e.code, e.message);
      return { success: false, error: friendlyError(e.code) };
    }
  };

  // ── Email + Password Sign-In ────────────────────────────────────────────────
  const loginWithPassword = async (email: string, password: string): Promise<{ success: boolean; error?: string }> => {
    if (!isFirebaseConfigured()) {
      return {
        success: false,
        error: '⚠️ Firebase is not configured. Please add your Firebase credentials to .env.local.',
      };
    }
    try {
      if (!email || !password) return { success: false, error: 'Email and password are required.' };
      const result = await signInWithEmailAndPassword(auth, email, password);
      try {
        const firestoreData = await upsertUserInFirestore(result.user);
        const profile = mapFirebaseUser(result.user, firestoreData);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('setupComplete', 'true');
        if (firestoreData && firestoreData.progress) {
          localStorage.setItem('appRealtimeState', JSON.stringify(firestoreData.progress));
          store.reloadFromStorage();
        }
      } catch {
        const profile = mapFirebaseUser(result.user);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('setupComplete', 'true');
      }
      return { success: true };
    } catch (e: any) {
      return { success: false, error: friendlyError(e.code) };
    }
  };

  // ── Register ────────────────────────────────────────────────────────────────
  const registerWithPassword = async (email: string, password: string, name: string): Promise<{ success: boolean; error?: string }> => {
    if (!isFirebaseConfigured()) {
      return {
        success: false,
        error: '⚠️ Firebase is not configured. Please add your Firebase credentials to .env.local.',
      };
    }
    try {
      if (!email || !password || !name) return { success: false, error: 'All fields are required.' };
      if (password.length < 6) return { success: false, error: 'Password must be at least 6 characters.' };

      const result = await createUserWithEmailAndPassword(auth, email, password);
      await firebaseUpdateProfile(result.user, { displayName: name });
      try {
        const firestoreData = await upsertUserInFirestore(result.user, { name, provider: 'password' });
        const profile = mapFirebaseUser(result.user, firestoreData);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('userName', name);
        if (firestoreData && firestoreData.progress) {
          localStorage.setItem('appRealtimeState', JSON.stringify(firestoreData.progress));
          store.reloadFromStorage();
        }
      } catch {
        const profile = mapFirebaseUser(result.user);
        setUser(profile);
        localStorage.setItem('userProfile', JSON.stringify(profile));
        localStorage.setItem('userName', name);
      }
      return { success: true };
    } catch (e: any) {
      return { success: false, error: friendlyError(e.code) };
    }
  };

  // ── Logout ──────────────────────────────────────────────────────────────────
  const logout = async () => {
    if (isFirebaseConfigured()) await signOut(auth);
    setUser(null);
    setFirebaseUser(null);
    localStorage.removeItem('userProfile');
    localStorage.removeItem('setupComplete');
    localStorage.removeItem('appRealtimeState');
  };

  // ── Update Profile ──────────────────────────────────────────────────────────
  const updateProfile = async (updates: Partial<UserProfile>) => {
    if (!firebaseUser || !user) return;
    try {
      const ref = doc(db, 'users', firebaseUser.uid);
      await updateDoc(ref, { ...updates });
      if (updates.name) {
        await firebaseUpdateProfile(firebaseUser, { displayName: updates.name });
      }
      const updated = { ...user, ...updates };
      setUser(updated);
      localStorage.setItem('userProfile', JSON.stringify(updated));
    } catch (e) {
      console.error('Profile update failed:', e);
    }
  };

  return (
    <AuthContext.Provider value={{ user, firebaseUser, isLoading, loginWithGoogle, loginWithPassword, registerWithPassword, logout, updateProfile }}>
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used within AuthProvider');
  return ctx;
};
