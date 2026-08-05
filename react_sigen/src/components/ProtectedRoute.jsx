import React from "react";
import { Navigate } from "react-router-dom";
import { validarTokenSeguridad, getNormalizedRole } from "../utils/auth";

export default function ProtectedRoute({ children, allowedRoles }) {
    const payload = validarTokenSeguridad();
    const rawUser = localStorage.getItem("user");

    if (!payload || !rawUser) {
        return <Navigate to="/login" replace />;
    }

    let user = {};
    try { user = JSON.parse(rawUser); } catch(e) {}

    const tokenRoleName = getNormalizedRole(payload.role_name || payload.role, true);
    const userRoleName = getNormalizedRole(user.role_name || user.role_id || user.role, false);
    const roleName = tokenRoleName || userRoleName;

    // Admin tiene libre acceso a todo
    if (roleName === "admin") {
        return children;
    }

    if (allowedRoles && !allowedRoles.includes(roleName)) {
        // Redirigir a su panel por defecto si no está autorizado
        let defaultPath = "/alumno";
        if (roleName === "profesor") defaultPath = "/profesor";
        else if (roleName === "preceptor") defaultPath = "/preceptor";
        else if (roleName === "panol") defaultPath = "/panol";
        else if (roleName === "oficina_alumnos") defaultPath = "/ofalumnos";
        
        return <Navigate to={defaultPath} replace />;
    }

    return children;
}
