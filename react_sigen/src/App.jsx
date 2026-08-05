import { HashRouter as Router, Routes, Route, Navigate } from "react-router-dom";
import Login from "./views/Login";
import AdminDashboard from "./views/AdminDashboard";
import AlumnoDashboard from "./views/AlumnoDashboard";
import ProfesorDashboard from "./views/ProfesorDashboard";
import PreceptorDashboard from "./views/PreceptorDashboard";
import ProtectedRoute from "./components/ProtectedRoute";
import PrivacyPolicy from "./views/PrivacyPolicy";
import PanolDashboard from "./views/PanolDashboard";
import OfalumnosDashboard from "./views/OfalumnosDashboard";
import BibliotecaDashboard from "./views/BibliotecaDashboard";

export default function App() {
    return (
        <Router>
            <Routes>
                {/* Rutas Públicas */}
                <Route path="/login" element={<Login />} />
                <Route path="/politica-privacidad" element={<PrivacyPolicy />} />
                
                {/* Rutas Protegidas */}
                <Route 
                    path="/admin" 
                    element={
                        <ProtectedRoute allowedRoles={["admin"]}>
                            <AdminDashboard />
                        </ProtectedRoute>
                    } 
                />
                
                <Route 
                    path="/alumno" 
                    element={
                        <ProtectedRoute allowedRoles={["alumno"]}>
                            <AlumnoDashboard />
                        </ProtectedRoute>
                    } 
                />
                
                <Route 
                    path="/profesor" 
                    element={
                        <ProtectedRoute allowedRoles={["profesor"]}>
                            <ProfesorDashboard />
                        </ProtectedRoute>
                    } 
                />
                
                <Route 
                    path="/preceptor" 
                    element={
                        <ProtectedRoute allowedRoles={["preceptor"]}>
                            <PreceptorDashboard />
                        </ProtectedRoute>
                    } 
                />

                <Route 
                    path="/panol" 
                    element={
                        <ProtectedRoute allowedRoles={["panol"]}>
                            <PanolDashboard />
                        </ProtectedRoute>
                    } 
                />

                <Route 
                    path="/ofalumnos" 
                    element={
                        <ProtectedRoute allowedRoles={["oficina_alumnos"]}>
                            <OfalumnosDashboard />
                        </ProtectedRoute>
                    } 
                />

                <Route 
                    path="/biblioteca" 
                    element={
                        <ProtectedRoute allowedRoles={["bibliotecario"]}>
                            <BibliotecaDashboard />
                        </ProtectedRoute>
                    } 
                />

                {/* Redirecciones por defecto */}
                <Route path="/" element={<Navigate to="/login" replace />} />
                <Route path="*" element={<Navigate to="/login" replace />} />
            </Routes>
        </Router>
    );
}
