const API_BASE = localStorage.getItem("SIGEN_API_BASE") || window.API_BASE || "http://127.0.0.1:8001";
let _schoolConfig = null;

async function loadSchoolConfig() {
    if (_schoolConfig) return _schoolConfig;
    try {
        const resp = await fetch(`${API_BASE}/school/config`, {
            headers: {
                "bypass-tunnel-reminder": "true"
            }
        });
        if (!resp.ok) throw new Error("Error al cargar configuración");
        _schoolConfig = await resp.json();
        applySchoolBranding(_schoolConfig);
        return _schoolConfig;
    } catch (e) {
        console.warn("No se pudo cargar config, usando valores por defecto");
        _schoolConfig = { name: "Mi Técnica", short_name: "Mi Técnica", primary_color: "#1a3a5c", secondary_color: "#e67e22", modules: { panol: true, campus: true, alumnos: true }, dashboards: [] };
        return _schoolConfig;
    }
}

function applySchoolBranding(config) {
    const root = document.documentElement;
    if (config.primary_color) root.style.setProperty("--primary-color", config.primary_color);
    if (config.secondary_color) root.style.setProperty("--secondary-color", config.secondary_color);
    if (config.font_family) root.style.setProperty("--font-family", config.font_family);
    document.title = config.name || "Mi Técnica";
    const logoEl = document.getElementById("school-logo");
    if (logoEl && config.logo) { logoEl.src = config.logo; logoEl.alt = config.name; }
    const nameEl = document.getElementById("school-name");
    if (nameEl) nameEl.textContent = config.short_name || config.name;
    const footerEl = document.getElementById("school-footer");
    if (footerEl) {
        const year = new Date().getFullYear();
        let text = (config.footer && config.footer.text) || "© {year} {school_name}";
        text = text.replace("{year}", year).replace("{school_name}", config.name);
        footerEl.textContent = text;
    }
    const loginTitle = document.getElementById("login-title");
    if (loginTitle && config.login) loginTitle.textContent = config.login.title || "Iniciar Sesión";
    const loginSubtitle = document.getElementById("login-subtitle");
    if (loginSubtitle && config.login) loginSubtitle.textContent = config.login.subtitle || "";
    const loginBg = document.getElementById("login-bg");
    if (loginBg && config.login && config.login.background_color) loginBg.style.backgroundColor = config.login.background_color;
}

// Selector Global de Dashboards
window.toggleDashDropdown = function(e) {
    if (e && e.stopPropagation) e.stopPropagation();
    const dropdown = document.getElementById("dashDropdown");
    if (!dropdown) return;

    if (dropdown.children.length === 0) {
        renderDashboardNavDropdown();
    }

    dropdown.classList.toggle("show");
};

document.addEventListener("click", function(e) {
    const dropdown = document.getElementById("dashDropdown");
    if (dropdown && dropdown.classList.contains("show")) {
        const switcher = e.target.closest(".dash-switcher");
        if (!switcher) {
            dropdown.classList.remove("show");
        }
    }
});

window.getPanelesAutorizadosUser = function(user) {
    if (!user) {
        try {
            user = JSON.parse(localStorage.getItem("user") || "{}");
        } catch(e) { user = {}; }
    }
    const role = Number(user.role_id !== undefined ? user.role_id : user.role);

    const allPanels = [
        { id: "alumno", name: "🎓 Campus Alumno", url: "dashboard_alumno.html", roles: [4, "alumno"] },
        { id: "preceptor", name: "📋 Preceptoría", url: "dashboard_preceptor.html", roles: [3, "preceptor"] },
        { id: "profesor", name: "👨‍🏫 Panel Profesor", url: "dashboard_profesor.html", roles: [5, "profesor"] },
        { id: "ofalumnos", name: "📁 Oficina de Alumnos", url: "dashboard_ofalumnos.html", roles: [1, "ofalumnos"] },
        { id: "biblioteca", name: "📚 Biblioteca Escolar", url: "dashboard_biblioteca.html", roles: [4, 5, 6, "biblioteca"] },
        { id: "panol", name: "🔧 Pañol y Herramientas", url: "dashboard_panol.html", roles: [2, "panol"] },
        { id: "admin", name: "⚙️ Panel Administrador", url: "dashboard_admin.html", roles: [6, 0, "admin"] }
    ];

    // 1. Admin siempre tiene acceso a todos los dashboards
    if (role === 6 || role === 0 || user.role === "admin") {
        return allPanels;
    }

    // 2. Si el usuario actual tiene mis_dashboards específicos asignados en su propio objeto
    if (user.mis_dashboards && Array.isArray(user.mis_dashboards) && user.mis_dashboards.length > 0) {
        return user.mis_dashboards;
    }

    // 3. Filtrar estrictamente por su rol principal (evitar usar mis_dashboards desactualizados de otros usuarios)
    const filtered = allPanels.filter(p => p.roles.includes(role) || p.roles.includes(user.role));
    if (filtered.length > 0) return filtered;

    return [{ id: "alumno", name: "🎓 Campus Alumno", url: "dashboard_alumno.html", roles: [4, "alumno"] }];
};

window.logoutUser = function() {
    localStorage.removeItem("auth_token");
    localStorage.removeItem("token");
    localStorage.removeItem("user");
    localStorage.removeItem("mis_dashboards");
    localStorage.removeItem("offline_email");
    localStorage.removeItem("offline_password");
    sessionStorage.clear();
    window.location.replace("index.html");
};

window.generarTokenSeguridad = function(user) {
    const roleVal = Number(user.role_id !== undefined ? user.role_id : user.role);
    const header = btoa(JSON.stringify({ alg: "HS256", typ: "JWT" }));
    const payload = btoa(JSON.stringify({
        sub: user.id || Date.now(),
        email: user.email,
        role: roleVal,
        name: user.name,
        exp: Date.now() + (8 * 60 * 60 * 1000)
    }));
    const signature = btoa(user.email + "_" + roleVal + "_mitecnica_secret_2026");
    const jwtToken = `${header}.${payload}.${signature}`;
    
    localStorage.setItem("auth_token", jwtToken);
    localStorage.setItem("token", jwtToken);
    sessionStorage.setItem("token", jwtToken);
    return jwtToken;
};

window.validarTokenSeguridad = function() {
    const token = localStorage.getItem("auth_token") || localStorage.getItem("token");
    if (!token || !token.includes(".")) return null;
    
    try {
        const parts = token.split(".");
        if (parts.length !== 3) return null;
        const payload = JSON.parse(atob(parts[1]));
        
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
        return null;
    }
};

window.getPanelesAutorizadosUser = function(user) {
    if (!user) {
        try {
            user = JSON.parse(localStorage.getItem("user") || "{}");
        } catch(e) { user = {}; }
    }

    function getNormalizedRole(roleVal, isDbId) {
        if (!roleVal) return "";
        if (typeof roleVal === "string") {
            const r = roleVal.toLowerCase().trim();
            if (r === "admin" || r === "superadmin") return "admin";
            if (r === "panol" || r === "pañolero" || r === "pañol") return "panol";
            if (r === "profesor" || r === "docente") return "profesor";
            if (r === "alumno" || r === "estudiante") return "alumno";
            if (r === "oficina_alumnos" || r === "oficina") return "oficina_alumnos";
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
            if (val === 6) return "oficina_alumnos";
            if (val === 7) return "bibliotecario";
            if (val === 8) return "preceptor";
        } else {
            if (val === 6 || val === 0) return "admin";
            if (val === 5) return "profesor";
            if (val === 4) return "alumno";
            if (val === 3) return "preceptor";
            if (val === 2) return "panol";
            if (val === 1) return "oficina_alumnos";
        }
        return "";
    }

    const roleName = getNormalizedRole(user.role_name || user.role_id || user.role, false);

    const allPanels = [
        { id: "alumno", name: "🎓 Campus Alumno", url: "dashboard_alumno.html", roles: ["alumno"] },
        { id: "preceptor", name: "📋 Preceptoría", url: "dashboard_preceptor.html", roles: ["preceptor"] },
        { id: "profesor", name: "👨‍🏫 Panel Profesor", url: "dashboard_profesor.html", roles: ["profesor"] },
        { id: "ofalumnos", name: "📁 Oficina de Alumnos", url: "dashboard_ofalumnos.html", roles: ["oficina_alumnos"] },
        { id: "biblioteca", name: "📚 Biblioteca Escolar", url: "dashboard_biblioteca.html", roles: ["alumno", "profesor", "bibliotecario"] },
        { id: "panol", name: "🔧 Pañol y Herramientas", url: "dashboard_panol.html", roles: ["panol"] },
        { id: "admin", name: "⚙️ Panel Administrador", url: "dashboard_admin.html", roles: ["admin"] }
    ];

    // Admin tiene acceso a todos los dashboards
    if (roleName === "admin") {
        return allPanels;
    }

    // 2. Si el usuario actual tiene mis_dashboards específicos asignados en su propio objeto
    if (user.mis_dashboards && Array.isArray(user.mis_dashboards) && user.mis_dashboards.length > 0) {
        return user.mis_dashboards;
    }

    // 3. Filtrar estrictamente por su rol principal
    const filtered = allPanels.filter(p => p.roles.includes(roleName));
    if (filtered.length > 0) return filtered;

    return [{ id: "alumno", name: "🎓 Campus Alumno", url: "dashboard_alumno.html", roles: ["alumno"] }];
};

window.protegerAccesoDashboard = function(currentDashboardKey) {
    const tokenPayload = window.validarTokenSeguridad();
    const rawUser = localStorage.getItem("user");

    if (!tokenPayload || !rawUser) {
        document.documentElement.innerHTML = '<div style="background:#06090e; color:#ef4444; height:100vh; display:flex; align-items:center; justify-content:center; font-family:sans-serif; font-size:1.4rem; font-weight:bold;">🔒 SESIÓN NO VÁLIDA O EXPIRADA - REDIRIGIENDO...</div>';
        alert("🔒 Debe iniciar sesión con un token de acceso válido.");
        window.location.replace("index.html");
        throw new Error("Token de sesión ausente o no válido");
    }

    let user = {};
    try { user = JSON.parse(rawUser); } catch(e) {}

    // Normalizar nombres de roles
    function getNormalizedRole(roleVal, isDbId) {
        if (!roleVal) return "";
        if (typeof roleVal === "string") {
            const r = roleVal.toLowerCase().trim();
            if (r === "admin" || r === "superadmin") return "admin";
            if (r === "panol" || r === "pañolero" || r === "pañol") return "panol";
            if (r === "profesor" || r === "docente") return "profesor";
            if (r === "alumno" || r === "estudiante") return "alumno";
            if (r === "oficina_alumnos" || r === "oficina") return "oficina_alumnos";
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
            if (val === 6) return "oficina_alumnos";
            if (val === 7) return "bibliotecario";
            if (val === 8) return "preceptor";
        } else {
            if (val === 6 || val === 0) return "admin";
            if (val === 5) return "profesor";
            if (val === 4) return "alumno";
            if (val === 3) return "preceptor";
            if (val === 2) return "panol";
            if (val === 1) return "oficina_alumnos";
        }
        return "";
    }

    const tokenRoleName = getNormalizedRole(tokenPayload.role_name || tokenPayload.role, true);
    const userRoleName = getNormalizedRole(user.role_name || user.role_id || user.role, false);
    const roleName = tokenRoleName || userRoleName;

    // Admin tiene libre acceso
    if (roleName === "admin") {
        return true;
    }

    // Mapear llaves de dashboard a roles permitidos
    const keyToRoles = {
        "admin": ["admin"],
        "profesor": ["profesor"],
        "alumno": ["alumno", "bibliotecario"],
        "biblioteca": ["alumno", "profesor", "bibliotecario"],
        "preceptor": ["preceptor"],
        "panol": ["panol"],
        "ofalumnos": ["oficina_alumnos"]
    };

    const allowed = keyToRoles[currentDashboardKey] || [];
    const isAllowed = allowed.includes(roleName);

    if (!isAllowed) {
        document.documentElement.innerHTML = `<div style="background:#06090e; color:#ef4444; height:100vh; display:flex; flex-direction:column; align-items:center; justify-content:center; font-family:sans-serif; gap:16px;">
            <div style="font-size:3rem;">⛔</div>
            <div style="font-size:1.4rem; font-weight:bold;">ACCESO NO AUTORIZADO</div>
            <div style="color:#94a3b8; font-size:0.95rem;">Tu usuario (${user.email || 'Usuario'}) no posee autorización para el panel de ${currentDashboardKey.toUpperCase()}.</div>
        </div>`;

        alert(`⛔ Acceso Denegado: Tu usuario (${user.name || user.email}) no posee permisos para acceder al panel de ${currentDashboardKey.toUpperCase()}.`);
        
        let targetUrl = "dashboard_alumno.html";
        if (roleName === "profesor") targetUrl = "dashboard_profesor.html";
        else if (roleName === "preceptor") targetUrl = "dashboard_preceptor.html";
        else if (roleName === "panol") targetUrl = "dashboard_panol.html";
        else if (roleName === "oficina_alumnos") targetUrl = "dashboard_ofalumnos.html";
        
        window.location.replace(targetUrl);
        throw new Error("Acceso denegado por rol no autorizado");
    }

    return true;
};

window.renderDashboardNavDropdown = function() {
    const dropdown = document.getElementById("dashDropdown");
    if (!dropdown) return;

    const user = JSON.parse(localStorage.getItem("user") || "{}");
    const dashboards = window.getPanelesAutorizadosUser(user);

    const currentPath = window.location.pathname.split("/").pop() || "dashboard_alumno.html";
    dropdown.innerHTML = "";

    dashboards.forEach(d => {
        let name = "Panel";
        let targetUrl = "dashboard_alumno.html";

        if (typeof d === "string") {
            name = d.charAt(0).toUpperCase() + d.slice(1);
            targetUrl = d.endsWith(".html") ? d : `dashboard_${d}.html`;
        } else if (d && typeof d === "object") {
            name = d.name || d.title || d.label || d.id || "Panel";
            targetUrl = d.url || (d.id ? `dashboard_${d.id}.html` : "dashboard_alumno.html");
        }

        if (targetUrl.includes("/")) {
            targetUrl = targetUrl.split("/").pop();
        }

        if (!name.includes("🎓") && !name.includes("📋") && !name.includes("👨‍🏫") && !name.includes("📁") && !name.includes("📚") && !name.includes("🔧") && !name.includes("⚙️")) {
            if (targetUrl.includes("alumno")) name = "🎓 " + name;
            else if (targetUrl.includes("preceptor")) name = "📋 " + name;
            else if (targetUrl.includes("profesor")) name = "👨‍🏫 " + name;
            else if (targetUrl.includes("ofalumnos")) name = "📁 " + name;
            else if (targetUrl.includes("biblioteca")) name = "📚 " + name;
            else if (targetUrl.includes("panol")) name = "🔧 " + name;
            else if (targetUrl.includes("admin")) name = "⚙️ " + name;
        }

        const isCurrent = currentPath === targetUrl;

        const a = document.createElement("a");
        a.href = targetUrl;
        a.innerHTML = (isCurrent ? "✓ " : "➡ ") + name;
        if (isCurrent) {
            a.style.color = "var(--accent-gold)";
            a.style.fontWeight = "bold";
        }
        dropdown.appendChild(a);
    });
};

document.addEventListener("DOMContentLoaded", () => {
    loadSchoolConfig();
    try { initProfileTasks(); } catch(e){}
    renderDashboardNavDropdown();
});

function isModuleEnabled(moduleName) {
    if (!_schoolConfig || !_schoolConfig.modules) return true;
    return _schoolConfig.modules[moduleName] !== false;
}

async function apiFetch(path, options = {}) {
    const apiBase = localStorage.getItem("SIGEN_API_BASE") || window.API_BASE || "http://127.0.0.1:8001";
    const cleanPath = path.startsWith('/') ? path : `/${path}`;
    const url = `${apiBase}${cleanPath}`;
    const token = localStorage.getItem("token") || sessionStorage.getItem("token");
    
    const headers = { 
        "Content-Type": "application/json", 
        "bypass-tunnel-reminder": "true",
        ...(token ? { Authorization: `Bearer ${token}` } : {}), 
        ...(options.headers || {}) 
    };

    try {
        const resp = await fetch(url, { ...options, headers });
        if (resp.status === 401) { 
            localStorage.removeItem("token"); 
            sessionStorage.removeItem("token");
            window.location.href = "index.html"; 
            throw new Error("Sesión expirada"); 
        }
        if (!resp.ok) { 
            const error = await resp.json().catch(() => ({ detail: `Error HTTP ${resp.status}` })); 
            throw new Error(error.detail || error.message || `Error ${resp.status}`); 
        }
        const data = await resp.json();
        if (!options.method || options.method.toUpperCase() === "GET") {
            try { localStorage.setItem(`cache_${cleanPath}`, JSON.stringify(data)); } catch(e){}
        }
        return data;
    } catch(err) {
        if ((!options.method || options.method.toUpperCase() === "GET") && localStorage.getItem(`cache_${cleanPath}`)) {
            console.warn(`[Offline Mode] Recuperando de caché local: ${cleanPath}`);
            return JSON.parse(localStorage.getItem(`cache_${cleanPath}`));
        }
        throw err;
    }
}

document.addEventListener("DOMContentLoaded", () => {
    loadSchoolConfig();
    initProfileTasks();
});

async function initProfileTasks() {
    const token = localStorage.getItem("token");
    if (!token) return;

    // Insertar estilos CSS requeridos de forma dinámica
    const styleEl = document.createElement("style");
    styleEl.textContent = `
        /* Widget de Perfil */
        .profile-widget-container {
            position: relative;
            display: inline-block;
            margin-right: 15px;
            font-family: var(--font-family, sans-serif);
        }
        .profile-avatar-btn {
            background: var(--primary-gradient, linear-gradient(135deg, #4f46e5 0%, #7c3aed 100%));
            color: white;
            border: none;
            width: 42px;
            height: 42px;
            border-radius: 50%;
            cursor: pointer;
            font-size: 1.2rem;
            display: flex;
            align-items: center;
            justify-content: center;
            box-shadow: 0 4px 10px rgba(79, 70, 229, 0.3);
            transition: transform 0.2s, box-shadow 0.2s;
            position: relative;
        }
        .profile-avatar-btn:hover {
            transform: scale(1.05);
            box-shadow: 0 6px 15px rgba(79, 70, 229, 0.4);
        }
        .profile-task-badge {
            position: absolute;
            top: -2px;
            right: -2px;
            background: #ef4444;
            color: white;
            border: 2px solid white;
            border-radius: 50%;
            width: 14px;
            height: 14px;
            font-size: 0.7rem;
            display: flex;
            align-items: center;
            justify-content: center;
            box-shadow: 0 0 8px #ef4444;
            animation: pulse-badge 2s infinite;
        }
        @keyframes pulse-badge {
            0% { transform: scale(1); box-shadow: 0 0 0 0 rgba(239, 68, 68, 0.7); }
            70% { transform: scale(1); box-shadow: 0 0 0 6px rgba(239, 68, 68, 0); }
            100% { transform: scale(1); box-shadow: 0 0 0 0 rgba(239, 68, 68, 0); }
        }
        
        /* Dropdown de Perfil */
        .profile-task-dropdown {
            position: absolute;
            right: 0;
            top: 50px;
            background: #ffffff;
            border: 1px solid rgba(0, 0, 0, 0.08);
            border-radius: 12px;
            box-shadow: 0 10px 25px rgba(0,0,0,0.1);
            width: 300px;
            z-index: 10000;
            padding: 16px;
            display: none;
            color: #1f2937;
        }
        .profile-task-dropdown.show {
            display: block;
            animation: fadeInDropdown 0.2s ease-out;
        }
        @keyframes fadeInDropdown {
            from { opacity: 0; transform: translateY(-10px); }
            to { opacity: 1; transform: translateY(0); }
        }
        .profile-dropdown-header {
            border-bottom: 1px solid #f3f4f6;
            padding-bottom: 10px;
            margin-bottom: 12px;
        }
        .profile-dropdown-header h4 {
            margin: 0 0 4px 0;
            color: #111827;
            font-size: 1rem;
            font-weight: 700;
        }
        .profile-dropdown-header p {
            margin: 0;
            color: #6b7280;
            font-size: 0.85rem;
        }
        
        /* Lista de tareas */
        .profile-tasks-section {
            background: #f9fafb;
            border-radius: 8px;
            padding: 12px;
            margin-bottom: 12px;
            border: 1px dashed rgba(79, 70, 229, 0.3);
        }
        .profile-tasks-title {
            font-size: 0.85rem;
            font-weight: 700;
            color: #4f46e5;
            margin: 0 0 8px 0;
            display: flex;
            align-items: center;
            gap: 6px;
        }
        .profile-task-list {
            list-style: none;
            padding: 0;
            margin: 0;
        }
        .profile-task-item {
            font-size: 0.8rem;
            color: #374151;
            margin-bottom: 6px;
            display: flex;
            align-items: center;
            gap: 8px;
        }
        .profile-task-item.done {
            text-decoration: line-through;
            color: #9ca3af;
        }
        .profile-task-icon-pending {
            color: #d97706;
            font-weight: bold;
        }
        .profile-task-icon-done {
            color: #059669;
            font-weight: bold;
        }
        .profile-tasks-btn {
            background: var(--primary-gradient, linear-gradient(135deg, #4f46e5 0%, #7c3aed 100%));
            color: white;
            border: none;
            width: 100%;
            padding: 8px 12px;
            border-radius: 6px;
            font-weight: 600;
            cursor: pointer;
            font-size: 0.85rem;
            transition: opacity 0.2s;
            margin-top: 8px;
        }
        .profile-tasks-btn:hover {
            opacity: 0.9;
        }
        
        /* Modal de Completar Datos */
        .task-modal-overlay {
            position: fixed;
            top: 0;
            left: 0;
            width: 100%;
            height: 100%;
            background: rgba(0, 0, 0, 0.4);
            backdrop-filter: blur(8px);
            -webkit-backdrop-filter: blur(8px);
            z-index: 20000;
            display: flex;
            align-items: center;
            justify-content: center;
            opacity: 0;
            pointer-events: none;
            transition: opacity 0.3s ease;
        }
        .task-modal-overlay.show {
            opacity: 1;
            pointer-events: auto;
        }
        .task-modal-card {
            background: #ffffff;
            border-radius: 16px;
            box-shadow: 0 20px 40px rgba(0,0,0,0.15);
            width: 90%;
            max-width: 480px;
            padding: 24px;
            transform: scale(0.9);
            transition: transform 0.3s ease;
            max-height: 90vh;
            overflow-y: auto;
            color: #1f2937;
        }
        .task-modal-overlay.show .task-modal-card {
            transform: scale(1);
        }
        .task-modal-header {
            margin-bottom: 20px;
        }
        .task-modal-header h3 {
            margin: 0 0 6px 0;
            font-size: 1.3rem;
            font-weight: 800;
            color: #111827;
        }
        .task-modal-header p {
            margin: 0;
            color: #6b7280;
            font-size: 0.9rem;
        }
        .task-form-group {
            margin-bottom: 16px;
        }
        .task-form-group label {
            display: block;
            margin-bottom: 6px;
            font-weight: 600;
            font-size: 0.85rem;
            color: #374151;
        }
        .task-form-group input {
            width: 100%;
            padding: 10px 12px;
            border: 1px solid #d1d5db;
            border-radius: 8px;
            font-size: 0.95rem;
            color: #1f2937;
            background: #f9fafb;
            transition: border-color 0.2s, box-shadow 0.2s;
        }
        .task-form-group input:focus {
            outline: none;
            border-color: #4f46e5;
            box-shadow: 0 0 0 3px rgba(79, 70, 229, 0.15);
            background: #ffffff;
        }
        .terms-box {
            background: #f3f4f6;
            border: 1px solid #e5e7eb;
            border-radius: 8px;
            padding: 12px;
            height: 100px;
            overflow-y: auto;
            font-size: 0.8rem;
            color: #4b5563;
            margin-bottom: 12px;
            line-height: 1.4;
        }
        .terms-check {
            display: flex;
            align-items: flex-start;
            gap: 8px;
            font-size: 0.85rem;
            color: #374151;
            cursor: pointer;
            user-select: none;
        }
        .terms-check input {
            margin-top: 3px;
        }
        .task-modal-actions {
            display: flex;
            gap: 12px;
            margin-top: 24px;
        }
        .task-modal-btn {
            flex: 1;
            padding: 10px 16px;
            border-radius: 8px;
            font-weight: 600;
            font-size: 0.95rem;
            cursor: pointer;
            transition: background 0.2s;
            border: none;
        }
        .task-modal-btn-submit {
            background: var(--primary-gradient, linear-gradient(135deg, #4f46e5 0%, #7c3aed 100%));
            color: white;
        }
        .task-modal-btn-submit:hover {
            opacity: 0.9;
        }
        .task-modal-btn-cancel {
            background: #e5e7eb;
            color: #4b5563;
        }
        .task-modal-btn-cancel:hover {
            background: #d1d5db;
        }
    `;
    document.head.appendChild(styleEl);

    try {
        const user = await apiFetch("/auth/me");
        
        // Verificar qué tareas están pendientes
        const hasPendingTasks = !user.dni || !user.domicilio || !user.fecha_nacimiento || !user.accepted_terms;
        
        // Insertar el widget de perfil en la cabecera (header.main-header)
        const header = document.querySelector("header.main-header");
        if (header) {
            // Buscamos un contenedor existente o creamos uno a la derecha
            let rightContainer = header.querySelector("div[style*='margin-right']");
            if (!rightContainer) {
                rightContainer = header.querySelector(".dash-switcher")?.parentNode || header;
            }

            const widgetHtml = `
                <div class="profile-widget-container" id="profileWidget">
                    <button class="profile-avatar-btn" id="profileAvatarBtn" title="Mi Perfil e Información">
                        ${user.name.charAt(0).toUpperCase()}
                        ${hasPendingTasks ? '<span class="profile-task-badge" id="profileTaskBadge">!</span>' : ''}
                    </button>
                    <div class="profile-task-dropdown" id="profileDropdown">
                        <div class="profile-dropdown-header">
                            <h4>${user.name}</h4>
                            <p>${user.email}</p>
                            <p style="font-size: 0.75rem; text-transform: uppercase; font-weight: bold; color: var(--primary-color, #4f46e5); margin-top: 4px;">Rol: ${user.role_name || 'Usuario'}</p>
                        </div>
                        
                        <div class="profile-tasks-section">
                            <h5 class="profile-tasks-title">
                                📋 Tareas de Registro
                            </h5>
                            <ul class="profile-task-list">
                                <li class="profile-task-item ${user.dni ? 'done' : ''}">
                                    <span class="${user.dni ? 'profile-task-icon-done' : 'profile-task-icon-pending'}">${user.dni ? '✓' : '⚠'}</span> 
                                    Completar DNI ${user.dni ? `(${user.dni})` : ''}
                                </li>
                                <li class="profile-task-item ${user.domicilio ? 'done' : ''}">
                                    <span class="${user.domicilio ? 'profile-task-icon-done' : 'profile-task-icon-pending'}">${user.domicilio ? '✓' : '⚠'}</span> 
                                    Completar Domicilio
                                </li>
                                <li class="profile-task-item ${user.fecha_nacimiento ? 'done' : ''}">
                                    <span class="${user.fecha_nacimiento ? 'profile-task-icon-done' : 'profile-task-icon-pending'}">${user.fecha_nacimiento ? '✓' : '⚠'}</span> 
                                    Completar Fecha de Nacimiento
                                </li>
                                <li class="profile-task-item ${user.accepted_terms ? 'done' : ''}">
                                    <span class="${user.accepted_terms ? 'profile-task-icon-done' : 'profile-task-icon-pending'}">${user.accepted_terms ? '✓' : '⚠'}</span> 
                                    Aceptar Términos y Condiciones
                                </li>
                            </ul>
                            
                            ${hasPendingTasks ? '<button class="profile-tasks-btn" id="completarDatosBtn">Completar Datos</button>' : '<p style="color:#059669; font-size:0.8rem; margin: 8px 0 0 0; text-align:center; font-weight:bold;">¡Cuenta Verificada! ✓</p>'}
                        </div>
                    </div>
                </div>
            `;

            // Insertamos el widget antes del switcher de dashboard o del botón de logout
            const tempDiv = document.createElement("div");
            tempDiv.innerHTML = widgetHtml;
            const widgetNode = tempDiv.firstElementChild;
            
            const switcherWrapper = header.querySelector(".dash-switcher")?.parentNode;
            if (switcherWrapper && switcherWrapper.parentNode === header) {
                header.insertBefore(widgetNode, switcherWrapper);
            } else {
                header.appendChild(widgetNode);
            }

            // Manejador del dropdown de perfil
            const avatarBtn = document.getElementById("profileAvatarBtn");
            const dropdown = document.getElementById("profileDropdown");
            avatarBtn.addEventListener("click", (e) => {
                e.stopPropagation();
                dropdown.classList.toggle("show");
            });

            document.addEventListener("click", (e) => {
                if (!widgetNode.contains(e.target)) {
                    dropdown.classList.remove("show");
                }
            });

            // Si hay tareas pendientes, agregar evento al botón de completar datos
            const compBtn = document.getElementById("completarDatosBtn");
            if (compBtn) {
                compBtn.addEventListener("click", () => {
                    dropdown.classList.remove("show");
                    openTasksModal(user);
                });
            }
        }

        // Crear el Modal Dinámicamente en el Body
        createTasksModalElement();

        // Forzar la apertura del modal si tiene tareas pendientes y está en el panel principal o dashboard
        if (hasPendingTasks) {
            setTimeout(() => {
                openTasksModal(user);
            }, 800);
        }

    } catch (err) {
        console.error("Error al inicializar tareas de usuario:", err);
    }
}

function createTasksModalElement() {
    if (document.getElementById("tasksModalOverlay")) return;

    const modalHtml = `
        <div class="task-modal-overlay" id="tasksModalOverlay">
            <div class="task-modal-card">
                <div class="task-modal-header">
                    <h3>Completar Datos de Cuenta</h3>
                    <p>Por favor, configure los siguientes datos obligatorios para continuar utilizando la plataforma.</p>
                </div>
                <form id="profileTasksForm">
                    <div class="task-form-group">
                        <label for="modal_dni">DNI / Documento</label>
                        <input type="text" id="modal_dni" placeholder="Ej: 40123456" required pattern="^[0-9]{7,10}$" title="Ingrese un DNI válido (solo números)">
                    </div>
                    <div class="task-form-group">
                        <label for="modal_domicilio">Domicilio Completo</label>
                        <input type="text" id="modal_domicilio" placeholder="Calle, Número, Localidad" required>
                    </div>
                    <div class="task-form-group">
                        <label for="modal_fecha_nac">Fecha de Nacimiento</label>
                        <input type="date" id="modal_fecha_nac" required>
                    </div>
                    
                    <label style="display:block; margin-bottom: 6px; font-weight: 600; font-size: 0.85rem; color: #374151;">Términos y Condiciones</label>
                    <div class="terms-box">
                        <strong>TÉRMINOS Y CONDICIONES DE USO</strong><br><br>
                        1. ACEPTACIÓN: Al utilizar esta plataforma escolar, el usuario acepta de conformidad los términos de uso y el tratamiento de sus datos personales con fines exclusivamente académicos y de gestión institucional.<br>
                        2. RESPONSABILIDAD: La cuenta es de uso personal e intransferible. El usuario se compromete a hacer un uso lícito y correcto de los recursos ofrecidos por la institución y a proteger sus credenciales de acceso.<br>
                        3. PRIVACIDAD: La escuela garantiza el resguardo de la información suministrada de acuerdo a la legislación vigente de protección de datos personales.
                    </div>
                    
                    <div class="task-form-group">
                        <label class="terms-check">
                            <input type="checkbox" id="modal_terms" required>
                            Acepto los <a href="privacy.html" target="_blank" style="color: #4f46e5; text-decoration: underline; font-weight: bold;">términos, condiciones y políticas de privacidad</a>.
                        </label>
                    </div>
                    
                    <p id="modal_error_msg" style="color: #ef4444; font-size: 0.85rem; margin: 10px 0; display: none;"></p>
                    
                    <div class="task-modal-actions">
                        <button type="button" class="task-modal-btn task-modal-btn-cancel" id="closeTasksModalBtn">Cerrar</button>
                        <button type="submit" class="task-modal-btn task-modal-btn-submit">Guardar Datos</button>
                    </div>
                </form>
            </div>
        </div>
    `;

    const tempDiv = document.createElement("div");
    tempDiv.innerHTML = modalHtml;
    document.body.appendChild(tempDiv.firstElementChild);

    // Eventos del formulario
    const form = document.getElementById("profileTasksForm");
    form.addEventListener("submit", async (e) => {
        e.preventDefault();
        
        const dni = document.getElementById("modal_dni").value.trim();
        const domicilio = document.getElementById("modal_domicilio").value.trim();
        const fecha_nacimiento = document.getElementById("modal_fecha_nac").value;
        const accepted_terms = document.getElementById("modal_terms").checked;
        const errorMsg = document.getElementById("modal_error_msg");
        
        errorMsg.style.display = "none";

        try {
            const updatedUser = await apiFetch("/auth/me/profile", {
                method: "PUT",
                body: JSON.stringify({ dni, domicilio, fecha_nacimiento, accepted_terms })
            });

            // Actualizar localStorage
            const localUser = JSON.parse(localStorage.getItem("user") || "{}");
            Object.assign(localUser, updatedUser);
            localStorage.setItem("user", JSON.stringify(localUser));

            // Cerrar modal
            closeTasksModal();
            
            // Recargar widget y estado general de la página para aplicar cambios
            alert("¡Datos actualizados correctamente!");
            window.location.reload();

        } catch (err) {
            errorMsg.textContent = err.message || "Error al actualizar los datos";
            errorMsg.style.display = "block";
        }
    });

    document.getElementById("closeTasksModalBtn").addEventListener("click", closeTasksModal);
}

function openTasksModal(user) {
    const overlay = document.getElementById("tasksModalOverlay");
    if (!overlay) return;

    // Rellenar campos existentes si los hay
    document.getElementById("modal_dni").value = user.dni || "";
    document.getElementById("modal_domicilio").value = user.domicilio || "";
    document.getElementById("modal_fecha_nac").value = user.fecha_nacimiento || "";
    document.getElementById("modal_terms").checked = user.accepted_terms || false;
    document.getElementById("modal_error_msg").style.display = "none";

    overlay.classList.add("show");
}

function closeTasksModal() {
    const overlay = document.getElementById("tasksModalOverlay");
    if (overlay) {
        overlay.classList.remove("show");
    }
}

// Modal de Soporte Técnico Global
window.openSupportModal = function() {
    let overlay = document.getElementById("supportModalOverlay");
    if (!overlay) {
        overlay = document.createElement("div");
        overlay.id = "supportModalOverlay";
        overlay.className = "modal";
        overlay.innerHTML = `
            <div class="modal-content" style="max-width: 480px;">
                <h3 style="color: var(--accent-gold); margin-bottom: 12px; display:flex; align-items:center; gap:8px;">💬 Soporte Técnico y Ayuda</h3>
                <p style="margin-bottom: 16px; color: var(--text-muted);">¿Tienes dudas o inconvenientes en la plataforma <strong>Mi Técnica</strong>? Contáctate con nuestro equipo de soporte:</p>
                <div style="background: rgba(255,255,255,0.03); border: 1px solid var(--border-color); padding: 16px; border-radius: var(--radius-md); margin-bottom: 20px;">
                    <p style="margin-bottom: 10px; color:#fff;"><strong>✉️ Email:</strong> <a href="mailto:soporte.mitecnica@gmail.com" style="color:var(--accent-gold);">soporte.mitecnica@gmail.com</a></p>
                    <p style="margin-bottom: 10px; color:#fff;"><strong>📞 Teléfono:</strong> (011) 4664-0516</p>
                    <p style="margin-bottom: 0; color:#fff;"><strong>🕒 Atención:</strong> Lunes a Viernes 08:00 a 18:00 hs</p>
                </div>
                <div class="modal-buttons">
                    <button class="btn btn-primary" onclick="document.getElementById('supportModalOverlay').classList.remove('active')">Entendido</button>
                </div>
            </div>
        `;
        document.body.appendChild(overlay);
    }
    overlay.classList.add("active");
};

window.logoutUser = function() {
    sessionStorage.clear();
    localStorage.clear();
    window.location.href = "index.html";
};

// Renderizado del Menú Lateral Adaptativo (Estructura de 3 Secciones)
window.renderDynamicSidebar = function() {
    let drawer = document.getElementById("sidebarDrawer");
    if (!drawer) return;

    const user = JSON.parse(localStorage.getItem("user") || "{}");
    const dashboards = window.getPanelesAutorizadosUser(user);

    const currentPath = window.location.pathname.split("/").pop() || "dashboard_alumno.html";

    let linksHtml = "";
    dashboards.forEach(d => {
        let name = "Panel";
        let targetUrl = "dashboard_alumno.html";

        if (typeof d === "string") {
            name = d.charAt(0).toUpperCase() + d.slice(1);
            targetUrl = d.endsWith(".html") ? d : `dashboard_${d}.html`;
        } else if (d && typeof d === "object") {
            name = d.name || d.title || d.label || d.id || "Panel";
            targetUrl = d.url || (d.id ? `dashboard_${d.id}.html` : "dashboard_alumno.html");
        }

        if (targetUrl.includes("/")) {
            targetUrl = targetUrl.split("/").pop();
        }

        if (!name.includes("🎓") && !name.includes("📋") && !name.includes("👨‍🏫") && !name.includes("📁") && !name.includes("📚") && !name.includes("🔧") && !name.includes("⚙️")) {
            if (targetUrl.includes("alumno")) name = "🎓 " + name;
            else if (targetUrl.includes("preceptor")) name = "📋 " + name;
            else if (targetUrl.includes("profesor")) name = "👨‍🏫 " + name;
            else if (targetUrl.includes("ofalumnos")) name = "📁 " + name;
            else if (targetUrl.includes("biblioteca")) name = "📚 " + name;
            else if (targetUrl.includes("panol")) name = "🔧 " + name;
            else if (targetUrl.includes("admin")) name = "⚙️ " + name;
        }

        const isCurrent = currentPath === targetUrl;
        linksHtml += `
            <a href="${targetUrl}" class="sidebar-nav-item" ${isCurrent ? 'style="color: var(--accent-gold); font-weight: bold;"' : ''}>
                ${isCurrent ? '⭐ ' : ''}${name}
            </a>
        `;
    });

    const driveUrl = user.drive_url || user.driveUrl || "https://drive.google.com/";

    drawer.innerHTML = `
        <div class="sidebar-header">
            <h3 class="sidebar-title">Mi Técnica Navigation</h3>
            <button class="sidebar-close-btn" id="closeSidebarBtn">✕</button>
        </div>

        <div class="sidebar-section-title">Mis Paneles Autorizados</div>
        <div class="sidebar-nav-list">
            ${linksHtml}
        </div>

        <div class="sidebar-section-title">Herramientas y Nube</div>
        <div class="sidebar-nav-list">
            <a href="${driveUrl}" target="_blank" rel="noopener noreferrer" class="sidebar-nav-item">
                ☁️ Mi Drive / Documentos
            </a>
            <button class="sidebar-nav-item" onclick="openSupportModal()">
                💬 Soporte Técnico
            </button>
        </div>

        <div class="sidebar-section-title">Cuenta y Sesión</div>
        <div class="sidebar-nav-list">
            <a href="index.html" class="sidebar-nav-item">
                🏠 Inicio (Portal Central)
            </a>
            <button class="sidebar-nav-item" onclick="logoutUser()" style="color: #ef4444;">
                🚪 Cerrar Sesión
            </button>
        </div>
    `;

    const closeBtn = document.getElementById("closeSidebarBtn");
    if (closeBtn) {
        closeBtn.addEventListener("click", () => {
            drawer.classList.remove("open");
            const backdrop = document.getElementById("sidebarBackdrop");
            if (backdrop) backdrop.classList.remove("open");
        });
    }
};

document.addEventListener("DOMContentLoaded", () => {
    loadSchoolConfig();
    try { initProfileTasks(); } catch(e){}
    renderDashboardNavDropdown();
    renderDynamicSidebar();
    try { window.injectProfileSystem(); } catch(e){ console.error("Error al inyectar perfil:", e); }
});

window.injectProfileSystem = function() {
    const user = JSON.parse(localStorage.getItem("user") || "{}");
    if (!user || !user.email) return;

    const logoutBtn = Array.from(document.querySelectorAll("button")).find(b => 
        b.textContent.includes("Cerrar Sesión") || 
        b.getAttribute("onclick")?.includes("cerrarSesion") || 
        b.getAttribute("onclick")?.includes("logoutUser")
    );
    
    if (logoutBtn && logoutBtn.parentNode) {
        if (!document.getElementById("btn-mi-perfil")) {
            const profileBtn = document.createElement("button");
            profileBtn.id = "btn-mi-perfil";
            profileBtn.className = "btn btn-secondary";
            profileBtn.style.padding = "8px 16px";
            profileBtn.style.fontSize = "0.85rem";
            profileBtn.style.marginRight = "10px";
            profileBtn.style.borderRadius = "8px";
            profileBtn.style.cursor = "pointer";
            profileBtn.innerHTML = "👤 Mi Perfil";
            profileBtn.onclick = () => window.openProfileModal();
            logoutBtn.parentNode.insertBefore(profileBtn, logoutBtn);
        }
    }

    if (!document.getElementById("profile-modal-styles")) {
        const style = document.createElement("style");
        style.id = "profile-modal-styles";
        style.innerHTML = `
            .profile-modal {
                display: none;
                position: fixed;
                top: 0;
                left: 0;
                width: 100%;
                height: 100%;
                background: rgba(0, 0, 0, 0.6);
                backdrop-filter: blur(8px);
                z-index: 10000;
                justify-content: center;
                align-items: center;
            }
            .profile-modal.show {
                display: flex;
            }
            .profile-modal-content {
                background: rgba(13, 27, 42, 0.95);
                border: 1px solid rgba(255, 255, 255, 0.1);
                border-radius: 16px;
                padding: 30px;
                width: 100%;
                max-width: 450px;
                color: #f3f4f6;
                box-shadow: 0 10px 30px rgba(0, 0, 0, 0.5);
                position: relative;
                font-family: 'Outfit', sans-serif;
            }
            .profile-modal-header {
                display: flex;
                justify-content: space-between;
                align-items: center;
                border-bottom: 1px solid rgba(255, 255, 255, 0.1);
                padding-bottom: 15px;
                margin-bottom: 20px;
            }
            .profile-modal-title {
                font-size: 1.3rem;
                font-weight: 700;
                background: linear-gradient(135deg, #ffffff 0%, #cbd5e1 100%);
                -webkit-background-clip: text;
                -webkit-text-fill-color: transparent;
            }
            .profile-close-btn {
                background: transparent;
                border: none;
                color: #9ca3af;
                font-size: 1.2rem;
                cursor: pointer;
            }
            .profile-close-btn:hover {
                color: #ffffff;
            }
            .profile-info-item {
                margin-bottom: 15px;
                font-size: 0.95rem;
            }
            .profile-info-label {
                color: #9ca3af;
                font-weight: 600;
                display: block;
                margin-bottom: 4px;
            }
            .profile-info-value {
                color: #f3f4f6;
            }
            .profile-form-group {
                margin-bottom: 15px;
            }
            .profile-form-label {
                color: #9ca3af;
                font-weight: 600;
                display: block;
                margin-bottom: 6px;
                font-size: 0.9rem;
            }
            .profile-input {
                width: 100%;
                padding: 10px 14px;
                border-radius: 8px;
                border: 1px solid rgba(255, 255, 255, 0.12);
                background: rgba(255, 255, 255, 0.05);
                color: #ffffff;
                font-size: 0.95rem;
            }
            .profile-input:focus {
                outline: none;
                border-color: #f39c12;
                background: rgba(255, 255, 255, 0.08);
            }
            .profile-btn-primary {
                width: 100%;
                background: linear-gradient(135deg, #f39c12 0%, #d35400 100%);
                border: none;
                color: white;
                padding: 12px;
                border-radius: 8px;
                font-weight: bold;
                cursor: pointer;
                transition: transform 0.2s;
            }
            .profile-btn-primary:hover {
                transform: scale(1.02);
            }
        `;
        document.head.appendChild(style);
    }

    if (!document.getElementById("mi-perfil-modal")) {
        const modal = document.createElement("div");
        modal.id = "mi-perfil-modal";
        modal.className = "profile-modal";
        
        let roleLabel = user.role_name || "Usuario";
        if (typeof roleLabel === "string" && roleLabel.length > 0) {
            roleLabel = roleLabel.charAt(0).toUpperCase() + roleLabel.slice(1);
        }

        modal.innerHTML = `
            <div class="profile-modal-content">
                <div class="profile-modal-header">
                    <span class="profile-modal-title">👤 Perfil de Usuario</span>
                    <button class="profile-close-btn" onclick="window.closeProfileModal()">✕</button>
                </div>
                <div style="margin-bottom: 25px; background: rgba(255, 255, 255, 0.02); padding: 15px; border-radius: 8px; border: 1px solid rgba(255, 255, 255, 0.05);">
                    <div class="profile-info-item">
                        <span class="profile-info-label">Nombre Completo</span>
                        <span class="profile-info-value" id="profile-user-name">${user.name || 'Cargando...'}</span>
                    </div>
                    <div class="profile-info-item">
                        <span class="profile-info-label">Correo Electrónico</span>
                        <span class="profile-info-value">${user.email || ''}</span>
                    </div>
                    <div class="profile-info-item">
                        <span class="profile-info-label">Rol</span>
                        <span class="profile-info-value" style="color: #f39c12; font-weight: bold;">${roleLabel}</span>
                    </div>
                </div>
                
                <h4 style="margin-bottom: 15px; font-weight: bold; font-size: 1rem; border-bottom: 1px solid rgba(255, 255, 255, 0.05); padding-bottom: 8px;">🔑 Cambiar Contraseña</h4>
                <form id="change-pass-form" onsubmit="window.handleWebChangePassword(event)">
                    <div class="profile-form-group">
                        <label class="profile-form-label">Contraseña Actual</label>
                        <input type="password" id="old-password" class="profile-input" required>
                    </div>
                    <div class="profile-form-group">
                        <label class="profile-form-label">Nueva Contraseña</label>
                        <input type="password" id="new-password" class="profile-input" minlength="6" required>
                    </div>
                    <button type="submit" class="profile-btn-primary">Actualizar Contraseña</button>
                    <div id="change-pass-msg" style="margin-top: 12px; font-size: 0.9rem; text-align: center; display: none;"></div>
                </form>
            </div>
        `;
        document.body.appendChild(modal);
    }
};

window.openProfileModal = function() {
    const modal = document.getElementById("mi-perfil-modal");
    if (modal) modal.classList.add("show");
};

window.closeProfileModal = function() {
    const modal = document.getElementById("mi-perfil-modal");
    if (modal) {
        modal.classList.remove("show");
        document.getElementById("change-pass-form")?.reset();
        const msgEl = document.getElementById("change-pass-msg");
        if (msgEl) msgEl.style.display = "none";
    }
};

window.handleWebChangePassword = async function(e) {
    e.preventDefault();
    const oldPass = document.getElementById("old-password").value;
    const newPass = document.getElementById("new-password").value;
    const msgEl = document.getElementById("change-pass-msg");
    const token = localStorage.getItem("auth_token") || localStorage.getItem("token");

    msgEl.style.display = "block";
    msgEl.style.color = "#9ca3af";
    msgEl.textContent = "Guardando cambios...";

    try {
        const res = await fetch(`${API_BASE}/auth/me/change-password`, {
            method: "PUT",
            headers: {
                "Content-Type": "application/json",
                "Authorization": `Bearer ${token}`
            },
            body: JSON.stringify({ old_password: oldPass, new_password: newPass })
        });
        
        const data = await res.json();
        if (res.ok) {
            msgEl.style.color = "#10b981";
            msgEl.textContent = "✓ ¡Contraseña actualizada con éxito!";
            setTimeout(() => {
                window.closeProfileModal();
            }, 1500);
        } else {
            msgEl.style.color = "#ef4444";
            msgEl.textContent = "❌ " + (data.detail || "Error al actualizar la contraseña.");
        }
    } catch(err) {
        console.error(err);
        msgEl.style.color = "#ef4444";
        msgEl.textContent = "❌ Error de conexión con el servidor.";
    }
};
