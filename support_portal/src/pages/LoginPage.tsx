import { useState, type FormEvent } from 'react';
import { Eye, EyeOff, Lock, Phone, ShieldAlert } from 'lucide-react';
import { useAuth } from '../auth/AuthContext';
import { extractErrorMessage } from '../api/client';
import { BrandLogo } from '../components/BrandLogo';

export function LoginPage() {
  const { login } = useAuth();
  const [phoneNumber, setPhoneNumber] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const handleSubmit = async (e: FormEvent<HTMLFormElement>) => {
    e.preventDefault();
    setError(null);
    if (!phoneNumber.trim() || !password) {
      setError('Please enter both your phone number and password.');
      return;
    }
    setSubmitting(true);
    try {
      await login(phoneNumber.trim(), password);
    } catch (err) {
      setError(extractErrorMessage(err));
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <div className="min-h-screen flex items-center justify-center bg-canvas p-4">
      <div className="w-full max-w-md rounded-2xl bg-white shadow-sm border border-hairline overflow-hidden">
        <div className="bg-hearth px-6 py-6 text-white">
          <BrandLogo variant="inverted" subtitle="Customer Support Portal" />
          <p className="mt-3 text-xs text-white/75 leading-relaxed">
            Manage service requests, coordinate technicians, and assist customers from one place.
          </p>
        </div>

        <form onSubmit={handleSubmit} className="p-6 space-y-4">
          <div>
            <h1 className="font-display text-lg font-bold text-hearth">Sign in to Support Desk</h1>
            <p className="mt-0.5 text-xs text-slate-500">
              Use your registered GHARSEWA staff phone number and password.
            </p>
          </div>

          {error && (
            <div
              role="alert"
              className="flex items-start gap-2.5 rounded-xl border border-rose-200 bg-rose-50 px-3.5 py-2.5 text-sm text-rose-700"
            >
              <ShieldAlert className="h-4 w-4 shrink-0 mt-0.5" />
              <span>{error}</span>
            </div>
          )}

          <div>
            <label
              htmlFor="support-phone"
              className="block text-xs font-semibold text-hearth mb-1.5"
            >
              Phone Number
            </label>
            <div className="relative">
              <Phone className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                id="support-phone"
                type="tel"
                autoComplete="username"
                placeholder="e.g. 98XXXXXXXX"
                value={phoneNumber}
                onChange={(e) => setPhoneNumber(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-surface-soft/60 pl-9 pr-3 py-2.5 text-sm text-hearth placeholder:text-slate-400 focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/20"
              />
            </div>
          </div>

          <div>
            <label
              htmlFor="support-password"
              className="block text-xs font-semibold text-hearth mb-1.5"
            >
              Password
            </label>
            <div className="relative">
              <Lock className="h-4 w-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
              <input
                id="support-password"
                type={showPassword ? 'text' : 'password'}
                autoComplete="current-password"
                placeholder="Enter your password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                className="w-full rounded-xl border border-hairline bg-surface-soft/60 pl-9 pr-10 py-2.5 text-sm text-hearth placeholder:text-slate-400 focus:border-primary focus:bg-white focus:outline-none focus:ring-2 focus:ring-primary/20"
              />
              <button
                type="button"
                onClick={() => setShowPassword((prev) => !prev)}
                aria-label={showPassword ? 'Hide password' : 'Show password'}
                className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded-md p-1 text-slate-400 hover:text-hearth cursor-pointer"
              >
                {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
              </button>
            </div>
          </div>

          <button
            type="submit"
            disabled={submitting}
            className="w-full rounded-xl bg-primary hover:bg-primary-dark disabled:opacity-60 text-white font-semibold py-2.5 text-sm transition-colors cursor-pointer"
          >
            {submitting ? 'Signing in...' : 'Sign In'}
          </button>

          <p className="text-[11px] text-center text-slate-500 pt-1">
            Access is restricted to authorized GHARSEWA Support staff.
          </p>
        </form>
      </div>
    </div>
  );
}
