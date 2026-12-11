import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  type User,
} from 'firebase/auth';
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { getClientAuth, isFirebaseWebConfigured } from '../lib/firebase';

interface AuthContextValue {
  user: User | null;
  loading: boolean;
  authError: string | null;
  isConfigured: boolean;
  signInAdmin: (email: string, password: string) => Promise<boolean>;
  logout: () => Promise<void>;
  clearAuthError: () => void;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState<boolean>(isFirebaseWebConfigured);
  const [authError, setAuthError] = useState<string | null>(null);

  useEffect(() => {
    const auth = getClientAuth();
    if (!auth) {
      setLoading(false);
      return;
    }

    const unsub = onAuthStateChanged(auth, async (nextUser) => {
      if (!nextUser) {
        setUser(null);
        setLoading(false);
        return;
      }

      try {
        const tokenResult = await nextUser.getIdTokenResult(true);
        if (tokenResult.claims.role !== 'admin') {
          await signOut(auth);
          setUser(null);
          setAuthError('NOT_AUTHORISED');
        } else {
          setUser(nextUser);
          setAuthError(null);
        }
      } catch {
        setUser(null);
      } finally {
        setLoading(false);
      }
    });

    return () => unsub();
  }, []);

  const signInAdmin = async (email: string, password: string): Promise<boolean> => {
    const auth = getClientAuth();
    if (!auth) {
      setAuthError('FIREBASE_NOT_CONFIGURED');
      return false;
    }
    setAuthError(null);
    const cred = await signInWithEmailAndPassword(auth, email.trim(), password);
    const tokenResult = await cred.user.getIdTokenResult(true);
    if (tokenResult.claims.role !== 'admin') {
      await signOut(auth);
      setUser(null);
      setAuthError('NOT_AUTHORISED');
      return false;
    }
    setUser(cred.user);
    return true;
  };

  const logout = async () => {
    const auth = getClientAuth();
    if (auth) {
      await signOut(auth);
    }
    setUser(null);
  };

  return (
    <AuthContext.Provider
      value={{
        user,
        loading,
        authError,
        isConfigured: isFirebaseWebConfigured,
        signInAdmin,
        logout,
        clearAuthError: () => setAuthError(null),
      }}
    >
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}
