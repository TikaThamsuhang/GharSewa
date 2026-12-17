import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider, useAuth } from './auth/AuthContext';
import { Layout } from './components/Layout';
import { LoginPage } from './pages/LoginPage';
import { DashboardPage } from './pages/DashboardPage';
import { TechniciansPage } from './pages/TechniciansPage';
import { BookingsPage } from './pages/BookingsPage';
import { CatalogPage } from './pages/CatalogPage';
import { UsersPage } from './pages/UsersPage';
import { ComplaintsPage } from './pages/ComplaintsPage';
import { QuotationsPaymentsPage } from './pages/QuotationsPaymentsPage';
import { ReviewsAuditPage } from './pages/ReviewsAuditPage';
import { SupportQueuePage } from './pages/SupportQueuePage';
import { SupportBookingDetailPage } from './pages/SupportBookingDetailPage';
import { PlatformSettingsPage } from './pages/PlatformSettingsPage';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: 1,
      refetchOnWindowFocus: false,
    },
  },
});

function AdminRouter() {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-slate-50 text-sm font-medium text-slate-500">
        Verifying operations session...
      </div>
    );
  }

  if (!user) {
    return <LoginPage />;
  }

  const isAdmin = user.role === 'ADMIN';

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route
          path="/"
          element={isAdmin ? <DashboardPage /> : <Navigate to="/support" replace />}
        />
        <Route path="/support" element={<SupportQueuePage />} />
        <Route path="/support/bookings/:id" element={<SupportBookingDetailPage />} />
        <Route path="/complaints" element={<ComplaintsPage />} />
        {isAdmin && (
          <>
            <Route path="/technicians" element={<TechniciansPage />} />
            <Route path="/bookings" element={<BookingsPage />} />
            <Route path="/catalog" element={<CatalogPage />} />
            <Route path="/users" element={<UsersPage />} />
            <Route path="/financials" element={<QuotationsPaymentsPage />} />
            <Route path="/settings" element={<PlatformSettingsPage />} />
            <Route path="/audit" element={<ReviewsAuditPage />} />
          </>
        )}
        <Route
          path="*"
          element={<Navigate to={isAdmin ? '/' : '/support'} replace />}
        />
      </Route>
    </Routes>
  );
}

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <BrowserRouter>
          <AdminRouter />
        </BrowserRouter>
      </AuthProvider>
    </QueryClientProvider>
  );
}
