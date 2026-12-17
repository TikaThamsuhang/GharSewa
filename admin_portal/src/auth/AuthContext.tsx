import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { adminApi } from '../api/adminApi';
import { extractErrorMessage, tokenStorage } from '../api/client';
import type { AdminUser } from '../types/admin';

interface AuthContextValue {
  user: AdminUser | null;
  loading: boolean;
  login: (phone: string, password: string) => Promise<void>;
  logout: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<AdminUser | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const restore = async () => {
      if (!tokenStorage.getAccess()) {
        setLoading(false);
        return;
      }
      try {
        const me = await adminApi.me();
        if (me.role !== 'ADMIN' && me.role !== 'CUSTOMER_SUPPORT') {
          tokenStorage.clear();
          setUser(null);
        } else {
          setUser(me);
        }
      } catch {
        tokenStorage.clear();
        setUser(null);
      } finally {
        setLoading(false);
      }
    };
    void restore();
  }, []);

  const login = async (phone: string, password: string) => {
    try {
      const { user: loggedInUser, tokens } = await adminApi.login(phone, password);
      if (loggedInUser.role !== 'ADMIN' && loggedInUser.role !== 'CUSTOMER_SUPPORT') {
        throw new Error('Access denied: Admin or Customer Support privileges are required for this portal.');
      }
      tokenStorage.setTokens(tokens.access, tokens.refresh);
      setUser(loggedInUser);
    } catch (err) {
      throw new Error(extractErrorMessage(err));
    }
  };

  const logout = async () => {
    const refresh = tokenStorage.getRefresh();
    try {
      if (refresh) await adminApi.logout(refresh);
    } catch {
      // ignore logout network errors
    } finally {
      tokenStorage.clear();
      setUser(null);
    }
  };

  return (
    <AuthContext.Provider value={{ user, loading, login, logout }}>
      {children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}
