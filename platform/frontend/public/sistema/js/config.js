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
    document.title = config.name || "SIGEN";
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

function isModuleEnabled(moduleName) {
    if (!_schoolConfig || !_schoolConfig.modules) return true;
    return _schoolConfig.modules[moduleName] !== false;
}

async function apiFetch(path, options = {}) {
    const url = `${API_BASE}${path}`;
    const token = localStorage.getItem("token");
    const headers = { 
        "Content-Type": "application/json", 
        "bypass-tunnel-reminder": "true",
        ...(token ? { Authorization: `Bearer ${token}` } : {}), 
        ...options.headers 
    };
    const resp = await fetch(url, { ...options, headers });
    if (resp.status === 401) { localStorage.removeItem("token"); window.location.href = "login.html"; throw new Error("Sesión expirada"); }
    if (!resp.ok) { const error = await resp.json().catch(() => ({ detail: "Error" })); throw new Error(error.detail || `Error ${resp.status}`); }
    return resp.json();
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
            
            if (header.querySelector(".dash-switcher")) {
                header.insertBefore(widgetNode, header.querySelector(".dash-switcher"));
            } else if (header.querySelector("button[onclick*='logout']")) {
                header.insertBefore(widgetNode, header.querySelector("button[onclick*='logout']").parentNode);
            } else if (header.querySelector("button[onclick*='cerrarSesion']")) {
                header.insertBefore(widgetNode, header.querySelector("button[onclick*='cerrarSesion']").parentNode);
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

// ================= BARRA LATERAL DESPLEGABLE (DRAWER DESDE LA IZQUIERDA) =================
document.addEventListener("DOMContentLoaded", async () => {
    const hamburgerBtn = document.getElementById("hamburgerBtn");
    
    if (hamburgerBtn) {
        // Crear Backdrop transparente si no existe
        let backdrop = document.getElementById("sidebarBackdrop");
        if (!backdrop) {
            backdrop = document.createElement("div");
            backdrop.id = "sidebarBackdrop";
            backdrop.className = "sidebar-backdrop";
            document.body.appendChild(backdrop);
        }
        
        // Crear Drawer Lateral si no existe
        let drawer = document.getElementById("sidebarDrawer");
        if (!drawer) {
            drawer = document.createElement("div");
            drawer.id = "sidebarDrawer";
            drawer.className = "sidebar-drawer";
            document.body.appendChild(drawer);
        }

        // Construir contenido del Drawer
        let panelName = "Panel Institucional";
        const currentPath = window.location.pathname;
        if (currentPath.includes("dashboard_profesor.html")) panelName = "Panel Profesor";
        else if (currentPath.includes("dashboard_panol.html")) panelName = "Panel Pañol";
        else if (currentPath.includes("dashboard_ofalumnos.html")) panelName = "Panel Oficina Alumnos";
        else if (currentPath.includes("dashboard_alumno.html")) panelName = "Panel Alumno";
        else if (currentPath.includes("dashboard_admin.html")) panelName = "Panel Admin";

        // HTML interno de la barra lateral
        drawer.innerHTML = `
            <div class="sidebar-header">
                <h3 class="sidebar-title">SIGEN Navigation</h3>
                <button class="sidebar-close-btn" id="closeSidebarBtn">✖</button>
            </div>

            <!-- Seleccionar Dashboard -->
            <div class="sidebar-section-title">Cambiar de Panel</div>
            <div class="dash-switcher">
                <button class="dash-btn" id="dashBtn" onclick="toggleDashDropdown()">⬇ ${panelName}</button>
                <div class="dash-dropdown" id="dashDropdown"></div>
            </div>

            <!-- Funciones del Panel Actual -->
            <div class="sidebar-section-title">Funciones del Panel</div>
            <div class="sidebar-nav-list" id="sidebarFunctionsList">
                <!-- Se poblará dinámicamente con las secciones del HTML -->
            </div>

            <!-- Navegación General -->
            <div class="sidebar-section-title">Sistema</div>
            <div class="sidebar-nav-list">
                <a href="/" class="sidebar-nav-item">
                    <span>🏠</span> Inicio (Portal Central)
                </a>
                <button class="sidebar-nav-item" onclick="logoutUser()" style="color: #ef4444;">
                    <span>🚪</span> Cerrar Sesión
                </button>
            </div>
        `;

        // Poblar las funciones/secciones del panel actual de forma automática
        const functionsList = document.getElementById("sidebarFunctionsList");
        if (functionsList) {
            const sections = document.querySelectorAll(".admin-section, .solicitar-box, .activos-box, .panol-section, .tool-card");
            let foundCount = 0;
            sections.forEach((sec, idx) => {
                const titleEl = sec.querySelector("h2, h3, h4");
                if (titleEl && titleEl.textContent.trim()) {
                    foundCount++;
                    if (!sec.id) sec.id = `section-nav-${idx}`;
                    
                    const navItem = document.createElement("button");
                    navItem.className = "sidebar-nav-item";
                    navItem.innerHTML = `<span>📌</span> ${titleEl.textContent.trim()}`;
                    navItem.onclick = () => {
                        sec.scrollIntoView({ behavior: 'smooth' });
                        closeSidebar();
                    };
                    functionsList.appendChild(navItem);
                }
            });

            if (foundCount === 0) {
                functionsList.innerHTML = '<span style="color: #64748b; font-size: 0.85rem; padding: 6px 10px;">Funciones estándar activas</span>';
            }
        }

        // Eventos para abrir y cerrar el Sidebar
        function openSidebar() {
            drawer.classList.add("open");
            backdrop.classList.add("open");
        }

        function closeSidebar() {
            drawer.classList.remove("open");
            backdrop.classList.remove("open");
            const dropdown = document.getElementById("dashDropdown");
            if (dropdown) dropdown.classList.remove("show");
        }

        hamburgerBtn.addEventListener("click", (e) => {
            e.stopPropagation();
            if (drawer.classList.contains("open")) {
                closeSidebar();
            } else {
                openSidebar();
            }
        });

        backdrop.addEventListener("click", closeSidebar);
        const closeBtn = document.getElementById("closeSidebarBtn");
        if (closeBtn) closeBtn.addEventListener("click", closeSidebar);

        // Cargar dashboards asignados desde el servidor
        try {
            const apiBase = localStorage.getItem("SIGEN_API_BASE") || "http://127.0.0.1:8001";
            const token = sessionStorage.getItem("token");
            if (token) {
                const resp = await fetch(`${apiBase}/auth/mis-dashboards`, {
                    headers: {
                        "Authorization": `Bearer ${token}`,
                        "bypass-tunnel-reminder": "true"
                    }
                });
                if (resp.ok) {
                    const dashboards = await resp.json();
                    const dropdown = document.getElementById("dashDropdown");
                    if (dropdown) {
                        dropdown.innerHTML = "";
                        dashboards.forEach(d => {
                            const link = document.createElement("a");
                            link.href = `/sistema/${d.url}`;
                            link.textContent = d.name;
                            dropdown.appendChild(link);
                        });
                        if (dashboards.length === 0) {
                            dropdown.innerHTML = '<p style="color:#aaa; padding:10px; margin:0; text-align:center;">Sin otros paneles</p>';
                        }
                    }
                }
            }
        } catch (err) {
            console.error("Error al cargar la lista de dashboards:", err);
        }
    }
});

// Definir funciones globales para el menú
window.toggleDashDropdown = function() {
    const dropdown = document.getElementById("dashDropdown");
    if (dropdown) {
        dropdown.classList.toggle("show");
    }
};

window.logoutUser = function() {
    sessionStorage.clear();
    localStorage.removeItem("token");
    localStorage.removeItem("user");
    window.location.href = "/";
};
