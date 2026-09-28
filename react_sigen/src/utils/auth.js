export function getNormalizedRole(roleVal, isDbId = false) {
    if (!roleVal) return "";
    if (typeof roleVal === "string") {
        const r = roleVal.toLowerCase().trim();
        if (r === "admin" || r === "superadmin") return "admin";
        if (r === "secretaria") return "secretaria";
        if (r === "panol" || r === "pañolero" || r === "pañol") return "panol";
        if (r === "profesor" || r === "docente") return "profesor";
        if (r === "alumno" || r === "estudiante") return "alumno";
        if (r === "oficina_alumnos" || r === "oficina") return "secretaria";
        if (r === "bibliotecario" || r === "biblioteca") return "bibliotecario";
        if (r === "preceptor") return "preceptor";
        return r;
    }
    const val = Number(roleVal);
    if (isDbId) {
        if (val === 1 || val === 2) return "admin";
        if (val === 3) return "panol";
        if (val === 4) return "profesor";
        if (val === 5) return "alumno";
        if (val === 6) return "secretaria"; // oficina_alumnos maps to secretaria
        if (val === 7) return "bibliotecario";
        if (val === 8) return "preceptor";
        if (val === 9) return "secretaria";
    } else {
        if (val === 9) return "secretaria";
        if (val === 6 || val === 0) return "admin";
        if (val === 5) return "profesor";
        if (val === 4) return "alumno";
        if (val === 3) return "preceptor";
        if (val === 2) return "panol";
        if (val === 1) return "secretaria";
    }
    return "";
}

// Codificación segura de Unicode a Base64
function utoa(str) {
    return btoa(unescape(encodeURIComponent(str)));
}

// Decodificación segura de Base64Url a Unicode
function atou(str) {
    let base64 = str.replace(/-/g, "+").replace(/_/g, "/");
    while (base64.length % 4) {
        base64 += "=";
    }
    return decodeURIComponent(escape(atob(base64)));
}

export function validarTokenSeguridad() {
    const token = sessionStorage.getItem("auth_token") || 
                  sessionStorage.getItem("token") || 
                  localStorage.getItem("auth_token") || 
                  localStorage.getItem("token");
    if (!token || !token.includes(".")) return null;
    
    try {
        const parts = token.split(".");
        if (parts.length !== 3) return null;
        
        const payload = JSON.parse(atou(parts[1]));
        
        let expMs = payload.exp;
        if (payload.exp && payload.exp < 9999999999) {
            expMs = payload.exp * 1000;
        }
        
        if (expMs && Date.now() > expMs) {
            console.warn("🔒 Token de sesión expirado");
            return null;
        }
        return payload;
    } catch(e) {
        console.error("Error validando token:", e);
        return null;
    }
}

export function getPanelesAutorizadosUser(user) {
    if (!user) {
        try {
            user = JSON.parse(localStorage.getItem("user") || "{}");
        } catch(e) { user = {}; }
    }

    const roleName = getNormalizedRole(user.role_name || user.role_id || user.role, false);

    // Los alumnos son estricta y únicamente alumnos
    if (roleName === "alumno") {
        return [
            { id: "alumno", name: "🎓 Campus Alumno", url: "/alumno", roles: ["alumno"] },
            { id: "perfil", name: "👤 Mi Perfil", url: "/perfil", roles: ["alumno"] }
        ];
    }

    const allPanels = [
        { id: "secretaria", name: "🏛️ Secretaría", url: "/secretaria", roles: ["secretaria"] },
        { id: "alumno", name: "🎓 Campus Alumno", url: "/alumno", roles: ["alumno"] },
        { id: "preceptor", name: "📋 Preceptoría", url: "/preceptor", roles: ["preceptor"] },
        { id: "profesor", name: "👨‍🏫 Panel Profesor", url: "/profesor", roles: ["profesor"] },
        { id: "biblioteca", name: "📚 Biblioteca Escolar", url: "/biblioteca", roles: ["alumno", "profesor", "bibliotecario"] },
        { id: "panol", name: "🔧 Pañol y Herramientas", url: "/panol", roles: ["panol"] },
        { id: "admin", name: "⚙️ Panel Administrador", url: "/admin", roles: ["admin"] },
        { id: "perfil", name: "👤 Mi Perfil", url: "/perfil", roles: ["alumno", "profesor", "admin", "panol", "bibliotecario", "preceptor", "secretaria"] }
    ];

    let userPanels = [];
    if (roleName === "admin") {
        // Admin NO tiene acceso al panel de Secretaría ni al Campus Alumno
        userPanels = allPanels.filter(p => p.id !== "secretaria" && p.id !== "alumno");
    } else if (roleName === "secretaria") {
        userPanels = allPanels.filter(p => p.roles.includes("secretaria") || p.id === "perfil");
    } else if (user.mis_dashboards && Array.isArray(user.mis_dashboards) && user.mis_dashboards.length > 0) {
        userPanels = [...user.mis_dashboards];
    } else {
        userPanels = allPanels.filter(p => p.roles.includes(roleName));
        if (userPanels.length === 0) {
            userPanels = [{ id: "alumno", name: "🎓 Campus Alumno", url: "/alumno", roles: ["alumno"] }];
        }
    }

    if (!userPanels.some(p => p.id === "perfil")) {
        userPanels.push({ id: "perfil", name: "👤 Mi Perfil", url: "/perfil", roles: ["alumno", "profesor", "admin", "panol", "bibliotecario", "preceptor", "secretaria"] });
    }

    return userPanels;
}

export function logoutUser() {
    localStorage.removeItem("auth_token");
    localStorage.removeItem("token");
    localStorage.removeItem("user");
    localStorage.removeItem("mis_dashboards");
    localStorage.removeItem("offline_email");
    localStorage.removeItem("offline_password");
    sessionStorage.clear();
    window.location.hash = "#/login";
}

export function generarTokenSeguridad(user) {
    const roleVal = Number(user.role_id !== undefined ? user.role_id : user.role);
    const header = utoa(JSON.stringify({ alg: "HS256", typ: "JWT" }));
    
    // Codificación segura para caracteres UTF-8 (ñ, acentos)
    const payload = utoa(JSON.stringify({
        sub: user.id || Date.now(),
        email: user.email,
        role: roleVal,
        name: user.name,
        exp: Date.now() + (8 * 60 * 60 * 1000)
    }));
    const signature = utoa(user.email + "_" + roleVal + "_mitecnica_secret_2026");
    const jwtToken = `${header}.${payload}.${signature}`;
    
    localStorage.setItem("auth_token", jwtToken);
    localStorage.setItem("token", jwtToken);
    sessionStorage.setItem("token", jwtToken);
    return jwtToken;
}
