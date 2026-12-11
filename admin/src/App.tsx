import type { ReactNode } from 'react';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { Toaster } from 'sonner';
import { LoadingSkeleton } from './components/States';
import { AuthProvider, useAuth } from './context/AuthContext';
import { I18nProvider } from './context/I18nContext';
import { ActivityLogPage } from './pages/ActivityLogPage';
import { AppointmentsPage } from './pages/AppointmentsPage';
import { DashboardPage } from './pages/DashboardPage';
import { IntegrationsPage } from './pages/IntegrationsPage';
import { LoginPage } from './pages/LoginPage';
import { PatientsPage } from './pages/PatientsPage';
import { PendingQueuePage } from './pages/PendingQueuePage';
import { ProfessionalDetailPage } from './pages/ProfessionalDetailPage';
import { ProfessionalsPage } from './pages/ProfessionalsPage';
import { SettingsPage } from './pages/SettingsPage';

function RequireAdmin({ children }: { children: ReactNode }) {
  const { user, loading } = useAuth();
  if (loading) {
    return (
      <div className="mx-auto max-w-4xl p-8">
        <LoadingSkeleton rows={6} />
      </div>
    );
  }
  if (!user) {
    return <Navigate to="/admin/login" replace />;
  }
  return <>{children}</>;
}

export function App() {
  return (
    <I18nProvider>
      <AuthProvider>
        <BrowserRouter>
          <Routes>
            <Route path="/admin/login" element={<LoginPage />} />
            <Route
              path="/admin"
              element={
                <RequireAdmin>
                  <DashboardPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/pending"
              element={
                <RequireAdmin>
                  <PendingQueuePage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/professionals"
              element={
                <RequireAdmin>
                  <ProfessionalsPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/professionals/:id"
              element={
                <RequireAdmin>
                  <ProfessionalDetailPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/patients"
              element={
                <RequireAdmin>
                  <PatientsPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/appointments"
              element={
                <RequireAdmin>
                  <AppointmentsPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/activity"
              element={
                <RequireAdmin>
                  <ActivityLogPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/integrations"
              element={
                <RequireAdmin>
                  <IntegrationsPage />
                </RequireAdmin>
              }
            />
            <Route
              path="/admin/settings"
              element={
                <RequireAdmin>
                  <SettingsPage />
                </RequireAdmin>
              }
            />
            <Route path="*" element={<Navigate to="/admin" replace />} />
          </Routes>
          <Toaster position="top-right" richColors />
        </BrowserRouter>
      </AuthProvider>
    </I18nProvider>
  );
}

export default App;
