import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { AuthProvider, useAuth } from './auth/AuthContext';
import { Layout } from './components/Layout';
import { LoginPage } from './pages/LoginPage';
import { SupportQueuePage } from './pages/SupportQueuePage';
import { SupportBookingDetailPage } from './pages/SupportBookingDetailPage';
import { ComplaintsPage } from './pages/ComplaintsPage';
import {
  SupportCustomersPage,
  SupportNotificationsPage,
  SupportSettingsPage,
  SupportTechniciansPage,
} from './pages/SupportDirectoryPages';

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      retry: 1,
      refetchOnWindowFocus: false,
    },
  },
});

function SupportRouter() {
  const { user, loading } = useAuth();

  if (loading) {
    return (
      <div className="min-h-screen flex items-center justify-center bg-canvas text-sm font-medium text-slate-500">
        Verifying support session...
      </div>
    );
  }

  if (!user) {
    return <LoginPage />;
  }

  return (
    <Routes>
      <Route element={<Layout />}>
        <Route path="/" element={<SupportQueuePage />} />
        <Route path="/bookings/:id" element={<SupportBookingDetailPage />} />
        <Route path="/complaints" element={<ComplaintsPage />} />
        <Route path="/customers" element={<SupportCustomersPage />} />
        <Route path="/technicians" element={<SupportTechniciansPage />} />
        <Route path="/notifications" element={<SupportNotificationsPage />} />
        <Route path="/settings" element={<SupportSettingsPage />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Route>
    </Routes>
  );
}

export default function App() {
  return (
    <QueryClientProvider client={queryClient}>
      <AuthProvider>
        <BrowserRouter>
          <SupportRouter />
        </BrowserRouter>
      </AuthProvider>
    </QueryClientProvider>
  );
}
