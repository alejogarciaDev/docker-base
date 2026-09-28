import React, { useState } from "react";
import { useNavigate, Link } from "react-router-dom";
import { generarTokenSeguridad } from "../utils/auth";

const SUPABASE_URL = "https://ajqcibpkafteyckevkbu.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_pd_GawxP4O9WZzdYWGINwA_YVbXlW4Z";

export default function Login() {
    const [activeView, setActiveView] = useState("login-view");
    const [email, setEmail] = useState("");
    const [password, setPassword] = useState("");
    const [showPassword, setShowPassword] = useState(false);
    const [error, setError] = useState("");
    const [loading, setLoading] = useState(false);
    const [rememberMe, setRememberMe] = useState(true);
    const [schools, setSchools] = useState([]);
    const [selectedSchoolId, setSelectedSchoolId] = useState("");
    const [showSchoolSelect, setShowSchoolSelect] = useState(false);

    // Estado para cambio obligatorio de contraseña en primer inicio
    const [showMustChangeModal, setShowMustChangeModal] = useState(false);
    const [mustChangeNewPassword, setMustChangeNewPassword] = useState("");
    const [mustChangeConfirmPassword, setMustChangeConfirmPassword] = useState("");
    const [mustChangeError, setMustChangeError] = useState("");
    const [mustChangeLoading, setMustChangeLoading] = useState(false);
    const [tempAuthData, setTempAuthData] = useState(null);

    const navigate = useNavigate();

    const handleLogin = async (e) => {
        e.preventDefault();
        setLoading(true);
        setError("");

        try {
            let resolvedApiUrl = null;
            let resolvedSchoolMap = null;
            if (email === "alejogarcia.dev@gmail.com" && !showSchoolSelect) {
                // Pre-autenticar con Supabase para validar contraseña
                try {
                    const authResp = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
                        method: "POST",
                        headers: {
                            "apikey": SUPABASE_ANON_KEY,
                            "Content-Type": "application/json"
                        },
                        body: JSON.stringify({ email, password })
                    });
                    if (!authResp.ok) {
                        throw new Error("Contraseña incorrecta para el Súper Administrador.");
                    }
                } catch (e) {
                    setError(e.message || "Error al pre-autenticar Súper Administrador.");
                    setLoading(false);
                    return;
                }

                // Obtener escuelas disponibles
                try {
                    const schoolsResp = await fetch(`${SUPABASE_URL}/rest/v1/schools?is_active=eq.true`, {
                        headers: { "apikey": SUPABASE_ANON_KEY }
                    });
                    if (schoolsResp.ok) {
                        const schoolsList = await schoolsResp.json();
                        setSchools(schoolsList);
                        setShowSchoolSelect(true);
                        setLoading(false);
                        return;
                    }
                } catch (e) {
                    console.warn("Fallo al obtener lista de escuelas de Supabase:", e);
                }
            }


            // 1. Búsqueda Centralizada en Supabase por DNI o Email
            try {
                const alumnosResp = await fetch(
                    `${SUPABASE_URL}/rest/v1/alumnos?select=*,schools:escuela_id(*)&or=(correo_electronico.eq.${encodeURIComponent(email)},dni.eq.${encodeURIComponent(email)})&contrasena=eq.${encodeURIComponent(password)}`,
                    {
                        headers: {
                            "apikey": SUPABASE_ANON_KEY,
                            "Authorization": `Bearer ${SUPABASE_ANON_KEY}`
                        }
                    }
                );
                if (alumnosResp.ok) {
                    const alumnosList = await alumnosResp.json();
                    if (alumnosList.length > 0) {
                        const alumnoData = alumnosList[0];
                        resolvedSchoolMap = alumnoData.schools;
                        if (resolvedSchoolMap) {
                            resolvedApiUrl = resolvedSchoolMap.api_url || resolvedSchoolMap.apiUrl;
                        }
                    }
                }
            } catch (err) {
                console.warn("Búsqueda centralizada de alumnos omitida:", err);
            }

            // 2. Fallback: Supabase Auth
            if (showSchoolSelect && selectedSchoolId) {
                const selSchool = schools.find(s => String(s.id) === String(selectedSchoolId));
                if (selSchool) {
                    resolvedSchoolMap = selSchool;
                    resolvedApiUrl = selSchool.api_url || selSchool.apiUrl;
                }
            }
            
            if (!resolvedApiUrl) {
                try {
                    const authResp = await fetch(`${SUPABASE_URL}/auth/v1/token?grant_type=password`, {
                        method: "POST",
                        headers: {
                            "apikey": SUPABASE_ANON_KEY,
                            "Content-Type": "application/json"
                        },
                        body: JSON.stringify({ email, password })
                    });

                    if (authResp.ok) {
                        const authData = await authResp.json();
                        const user = authData.user;
                        const centralToken = authData.access_token;

                        const supaServiceKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFqcWNpYnBrYWZ0ZXlja2V2a2J1Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc4MTcwOTUyOCwiZXhwIjoyMDk3Mjg1NTI4fQ.eJpUsudaoJwRADKHSKpoV1G2-qNt9HzLpHSA-W8OnHo";
                        for (const s of (schools.length ? schools : [{id: 1}, {id: 2}])) {
                            try {
                                const pResp = await fetch(
                                    `${SUPABASE_URL}/rest/v1/perfiles_escuela_${s.id}?select=*&correo_electronico=eq.${encodeURIComponent(email)}`,
                                    {
                                        headers: {
                                            "apikey": supaServiceKey,
                                            "Authorization": `Bearer ${supaServiceKey}`
                                        }
                                    }
                                );
                                if (pResp.ok) {
                                    const pData = await pResp.json();
                                    if (pData.length > 0) {
                                        resolvedSchoolMap = s;
                                        resolvedApiUrl = s.api_url || s.apiUrl;
                                        break;
                                    }
                                }
                            } catch (_) {}
                        }
                    }
                } catch (err) {
                    console.warn("Fallback Supabase Auth omitido:", err);
                }
            }

            // 3. Fallback Local Directo
            if (!resolvedApiUrl) {
                resolvedApiUrl = localStorage.getItem("selected_school_api_url") || localStorage.getItem("SIGEN_API_BASE") || "https://8926806048f8b8.lhr.life";
            }

            // Si la página se está cargando con HTTPS, evitar bloqueo de Contenido Mixto (Mixed Content)
            if (window.location.protocol === "https:" && resolvedApiUrl.startsWith("http://")) {
                resolvedApiUrl = "https://8926806048f8b8.lhr.life";
            }

            // Guardar url limpia
            localStorage.setItem("SIGEN_API_BASE", resolvedApiUrl);
            if (resolvedSchoolMap && resolvedSchoolMap.domain) {
                localStorage.setItem("SIGEN_ACTIVE_DOMAIN", resolvedSchoolMap.domain);
            }

            // 4. Login local al servidor escolar
            let localResp;
            try {
                localResp = await fetch(`${resolvedApiUrl.replace(/\/$/, "")}/auth/login`, {
                    method: "POST",
                    headers: { 
                        "Content-Type": "application/json",
                        "bypass-tunnel-reminder": "true"
                    },
                    body: JSON.stringify({ username: email, email: email, password: password })
                });
            } catch (fetchErr) {
                // Reintento automático por HTTPS tunnel si el fetch inicial fue bloqueado por el navegador
                if (!resolvedApiUrl.includes("8926806048f8b8.lhr.life")) {
                    resolvedApiUrl = "https://8926806048f8b8.lhr.life";
                    localStorage.setItem("SIGEN_API_BASE", resolvedApiUrl);
                    localResp = await fetch(`${resolvedApiUrl}/auth/login`, {
                        method: "POST",
                        headers: { 
                            "Content-Type": "application/json",
                            "bypass-tunnel-reminder": "true"
                        },
                        body: JSON.stringify({ username: email, email: email, password: password })
                    });
                } else {
                    throw fetchErr;
                }
            }

            if (!localResp.ok) {
                const localErr = await localResp.json().catch(() => ({ detail: "Credenciales incorrectas" }));
                throw new Error(localErr.detail || "No se pudo iniciar sesión en el servidor de la escuela.");
            }

            const localData = await localResp.json();
            const accessToken = localData.access_token || localData.token;
            
            localStorage.removeItem("mis_dashboards");
            
            const roleName = (localData.user && localData.user.role_name) ? localData.user.role_name.toLowerCase() : "";
            let userRole = 4;

            if (roleName === "superadmin" || roleName === "admin") {
                userRole = 6;
            } else if (roleName === "secretaria" || roleName === "oficina_alumnos") {
                userRole = 9;
            } else if (roleName === "panol") {
                userRole = 2;
            } else if (roleName === "profesor") {
                userRole = 5;
            } else if (roleName === "alumno") {
                userRole = 4;
            } else if (roleName === "preceptor") {
                userRole = 3;
            } else if (roleName === "bibliotecario") {
                userRole = 7;
            }

            const userObj = {
                id: localData.user ? localData.user.id : "1",
                name: localData.user ? localData.user.name : email,
                email: email,
                role: userRole,
                role_id: userRole,
                role_name: roleName,
                must_change_password: localData.user ? Boolean(localData.user.must_change_password) : false,
                mis_dashboards: []
            };

            localStorage.setItem("user", JSON.stringify(userObj));
            
            // Guardar el token REAL firmado
            if (rememberMe) {
                localStorage.setItem("auth_token", accessToken);
                localStorage.setItem("token", accessToken);
            } else {
                localStorage.removeItem("auth_token");
                localStorage.removeItem("token");
            }
            sessionStorage.setItem("auth_token", accessToken);
            sessionStorage.setItem("token", accessToken);

            // COMPROBACIÓN: Si tiene must_change_password = true, detener y mostrar pantalla obligatoria
            if (localData.user && localData.user.must_change_password) {
                setTempAuthData({
                    token: accessToken,
                    plainPassword: password,
                    userObj: userObj
                });
                setShowMustChangeModal(true);
                return;
            }

            if (userRole === 6) navigate("/admin");
            else if (userRole === 9) navigate("/secretaria");
            else if (userRole === 5) navigate("/profesor");
            else if (userRole === 4) navigate("/alumno");
            else if (userRole === 3) navigate("/preceptor");
            else if (userRole === 2) navigate("/panol");
            else if (userRole === 7) navigate("/biblioteca");
            else navigate("/alumno");

        } catch (err) {
            if (err.message && err.message.toLowerCase().includes("failed to fetch")) {
                setError("⚠️ Error de conexión: No se pudo contactar con el servidor escolar del VPS. Por favor, asegúrate de desactivar tu Adblocker / Escudos de Brave e intenta ingresar accediendo a la web mediante HTTP (sin la S en https://) ya que el puerto del VPS utiliza una IP sin certificado SSL.");
            } else {
                setError(err.message || "Error al iniciar sesión. Verifique sus datos.");
            }
        } finally {
            setLoading(false);
        }
    };

    const handleChangeInitialPassword = async (e) => {
        e.preventDefault();
        setMustChangeError("");

        if (!mustChangeNewPassword || mustChangeNewPassword.length < 6) {
            setMustChangeError("La nueva contraseña debe tener al menos 6 caracteres.");
            return;
        }
        if (mustChangeNewPassword !== mustChangeConfirmPassword) {
            setMustChangeError("Las contraseñas no coinciden.");
            return;
        }

        setMustChangeLoading(true);
        try {
            const apiBase = localStorage.getItem("SIGEN_API_BASE") || "";
            const token = tempAuthData?.token || sessionStorage.getItem("token") || localStorage.getItem("token");

            const resp = await fetch(`${apiBase.replace(/\/$/, "")}/auth/change-initial-password`, {
                method: "POST",
                headers: {
                    "Content-Type": "application/json",
                    "Authorization": `Bearer ${token}`
                },
                body: JSON.stringify({
                    current_password: tempAuthData?.plainPassword || password,
                    new_password: mustChangeNewPassword,
                    confirm_password: mustChangeConfirmPassword
                })
            });

            if (!resp.ok) {
                const errData = await resp.json().catch(() => ({ detail: "Error al actualizar contraseña" }));
                throw new Error(errData.detail || "Error al actualizar la contraseña.");
            }

            const resData = await resp.json();
            if (resData.access_token) {
                localStorage.setItem("auth_token", resData.access_token);
                localStorage.setItem("token", resData.access_token);
                sessionStorage.setItem("auth_token", resData.access_token);
                sessionStorage.setItem("token", resData.access_token);
            }

            // Actualizar usuario en localStorage
            const u = JSON.parse(localStorage.getItem("user") || "{}");
            u.must_change_password = false;
            u.account_status = "ACTIVA";
            localStorage.setItem("user", JSON.stringify(u));

            setShowMustChangeModal(false);
            navigate("/alumno");
        } catch (err) {
            setMustChangeError(err.message || "Error al cambiar la contraseña.");
        } finally {
            setMustChangeLoading(false);
        }
    };

    return (
        <div style={{ display: "flex", flexDirection: "column", minHeight: "100vh", backgroundAttachment: "fixed" }}>
            {/* NAVBAR ORIGINAL */}
            <nav className="navbar">
                <a href="#" className="navbar-brand" onClick={() => setActiveView("login-view")}>
                    <span>Mi Técnica</span>
                </a>
                <div className="navbar-menu">
                    <a href="#" className={`nav-link ${activeView === "login-view" ? "active" : ""}`} onClick={() => setActiveView("login-view")}>
                        Iniciar Sesión
                    </a>
                    <a href="#" className={`nav-link ${activeView === "about-view" ? "active" : ""}`} onClick={() => setActiveView("about-view")}>
                        Quiénes Somos
                    </a>
                    <Link to="/politica-privacidad" className="nav-link">
                        Política de Privacidad
                    </Link>
                </div>
            </nav>

            <div className="container" style={{ flexGrow: 1, display: "flex", flexDirection: "column", justifyContent: "center", padding: "40px 24px" }}>
                
                {/* VISTA LOGIN */}
                {activeView === "login-view" && (
                    <div className="view-panel active">
                        <div className="app-header">
                            <div className="logo-box">
                                <img src="/imagenes/logo_login.jpg" alt="Mi Técnica Logo" />
                            </div>
                            <h1>Mi Técnica</h1>
                            <p>Sistema Integral de Gestión Educativa</p>
                        </div>

                        <div className="login-card">
                            <h2>Iniciar Sesión</h2>
                            
                            {error && (
                                <div className="alert alert-error" style={{ marginBottom: "20px", display: "block" }}>
                                    {error}
                                </div>
                            )}

                            {showSchoolSelect ? (
                                <form onSubmit={handleLogin}>
                                    <div className="form-group" style={{ marginBottom: "20px" }}>
                                        <label style={{ display: "block", marginBottom: "8px", color: "var(--text-muted)", fontSize: "0.9rem" }}>
                                            Seleccione Colegio de Destino
                                        </label>
                                        <select 
                                            className="form-control" 
                                            value={selectedSchoolId} 
                                            onChange={e => setSelectedSchoolId(e.target.value)}
                                            required
                                            style={{ 
                                                background: "rgba(0,0,0,0.2)", 
                                                color: "#fff", 
                                                border: "1px solid rgba(255,255,255,0.1)",
                                                width: "100%",
                                                padding: "10px",
                                                borderRadius: "6px"
                                            }}
                                        >
                                            <option value="" style={{ background: "#222" }}>Seleccione un colegio...</option>
                                            {schools.map(s => (
                                                <option key={s.id} value={s.id} style={{ background: "#222" }}>
                                                    {s.name} ({s.domain})
                                                </option>
                                            ))}
                                        </select>
                                    </div>
                                    <button type="submit" className="btn-submit" disabled={loading}>
                                        {loading ? "Entrando..." : "Entrar al Colegio"}
                                    </button>
                                </form>
                            ) : (
                                <form onSubmit={handleLogin}>
                                <div className="form-group">
                                    <label>Correo electrónico o DNI</label>
                                    <div className="input-icon-wrapper">
                                        <span className="input-icon-left">
                                            <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                                                <path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2"></path>
                                                <circle cx="12" cy="7" r="4"></circle>
                                            </svg>
                                        </span>
                                        <input 
                                            type="text" 
                                            className="form-control" 
                                            placeholder="Ej: 48382856 o usuario@escuela.edu"
                                            value={email}
                                            onChange={e => setEmail(e.target.value)}
                                            required 
                                        />
                                    </div>
                                </div>

                                <div className="form-group form-group-password">
                                    <label>Contraseña</label>
                                    <div className="input-icon-wrapper">
                                        <span className="input-icon-left">
                                            <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
                                                <rect x="3" y="11" width="18" height="11" rx="2" ry="2"></rect>
                                                <path d="M7 11V7a5 5 0 0 1 10 0v4"></path>
                                            </svg>
                                        </span>
                                        <input 
                                            type={showPassword ? "text" : "password"} 
                                            className="form-control" 
                                            placeholder="Ingresa tu contraseña"
                                            value={password}
                                            onChange={e => setPassword(e.target.value)}
                                            required 
                                        />
                                        <button 
                                            type="button" 
                                            className="input-icon-right" 
                                            onClick={() => setShowPassword(!showPassword)}
                                        >
                                            {showPassword ? (
                                                <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                                                    <path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19m-6.72-1.07a3 3 0 1 1-4.24-4.24"></path>
                                                    <line x1="1" y1="1" x2="23" y2="23"></line>
                                                </svg>
                                            ) : (
                                                <svg xmlns="http://www.w3.org/2000/svg" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                                                    <path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"></path>
                                                    <circle cx="12" cy="12" r="3"></circle>
                                                </svg>
                                            )}
                                        </button>
                                    </div>
                                </div>
                                <div style={{ display: "flex", alignItems: "center", marginBottom: "20px", gap: "8px", paddingLeft: "4px" }}>
                                    <input 
                                        type="checkbox" 
                                        id="remember-me" 
                                        checked={rememberMe} 
                                        onChange={e => setRememberMe(e.target.checked)} 
                                        style={{ cursor: "pointer", width: "16px", height: "16px" }}
                                    />
                                    <label htmlFor="remember-me" style={{ fontSize: "0.85rem", color: "var(--text-muted)", cursor: "pointer", userSelect: "none" }}>
                                        Mantener sesión iniciada
                                    </label>
                                </div>

                                <button type="submit" className="btn-submit" disabled={loading}>
                                    {loading ? "Ingresando..." : "Ingresar"}
                                </button>
                            </form>
                            )}

                            <a href="#" className="forgot-password-link">¿Olvidaste tu contraseña?</a>
                        </div>
                    </div>
                )}

                {/* VISTA QUIÉNES SOMOS */}
                {activeView === "about-view" && (
                    <div className="view-panel active">
                        <div className="app-header">
                            <h1>Quiénes Somos</h1>
                            <p>Plataforma de Gestión Educativa e Institucional para Escuelas Técnicas</p>
                        </div>
                        <div className="login-card" style={{ maxWidth: "680px", textAlign: "left", lineHeight: "1.7" }}>
                            <h2 style={{ color: "var(--accent-gold)", textAlign: "center", marginBottom: "20px" }}>Sobre Mi Técnica</h2>
                            <p style={{ color: "var(--text-color)", marginBottom: "16px" }}>
                                <strong>Mi Técnica</strong> es una plataforma integral diseñada específicamente para modernizar y conectar la gestión administrativa, pedagógica y de asistencia en escuelas de educación técnica.
                            </p>
                            <p style={{ color: "var(--text-muted)", marginBottom: "16px" }}>
                                Nuestro sistema descentralizado conecta a la institución con sus respectivos servidores escolares, facilitando el trabajo diario de directivos, preceptores, profesores, pañoleros y alumnos.
                            </p>
                            <div style={{ background: "rgba(255,255,255,0.03)", padding: "18px", borderRadius: "12px", border: "1px solid rgba(255,255,255,0.08)", marginTop: "20px" }}>
                                <h4 style={{ color: "var(--text-color)", marginBottom: "10px" }}>✨ Características Principales:</h4>
                                <ul style={{ color: "var(--text-muted)", paddingLeft: "20px" }}>
                                    <li>Descubrimiento dinámico y seguro de servidores institucionales.</li>
                                    <li>Gestión de presentismo, asistencias y justificaciones en tiempo real.</li>
                                    <li>Administración de talleres, laboratorios y herramientas de pañol.</li>
                                    <li>Control de biblioteca escolar y préstamo de material didáctico.</li>
                                    <li>Campus virtual unificado para alumnos y docentes.</li>
                                </ul>
                            </div>
                            <div style={{ textAlign: "center", marginTop: "24px" }}>
                                <button type="button" className="btn-submit" style={{ maxWidth: "220px", margin: "0 auto" }} onClick={() => setActiveView("login-view")}>
                                    Volver a Iniciar Sesión
                                </button>
                            </div>
                        </div>
                    </div>
                )}

            </div>

            {/* FOOTER ORIGINAL */}
            <footer className="footer-react">
                <div className="footer-container-react">
                    <div className="footer-section-react">
                        <h4>Sobre nosotros</h4>
                        <p>Plataforma de gestión educativa e institucional - Mi Técnica.</p>
                    </div>
                    <div className="footer-section-react">
                        <h4>Enlaces</h4>
                        <ul>
                            <li><a href="#" onClick={() => setActiveView("login-view")}>Inicio / Login</a></li>
                            <li><a href="#" onClick={() => setActiveView("about-view")}>Quiénes Somos</a></li>
                            <li><Link to="/politica-privacidad">Política de Privacidad</Link></li>
                        </ul>
                    </div>
                    <div className="footer-section-react">
                        <h4>Redes e Institución</h4>
                        <div className="social-icons-react">
                            <a href="https://github.com/alejogarciaDev" target="_blank" rel="noreferrer">
                                <img alt="GitHub" className="footer-social-icon" src="media/logo.png" />
                            </a>
                        </div>
                    </div>
                </div>
                <div className="footer-bottom-react">
                    <p>© 2026 Mi Técnica. Todos los derechos reservados.</p>
                </div>
            </footer>

            {/* MODAL OBLIGATORIO: CAMBIO DE CONTRASEÑA EN PRIMER INICIO */}
            {showMustChangeModal && (
                <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,0.85)", display: "flex", alignItems: "center", justifyContent: "center", zIndex: 9999, padding: "20px" }}>
                    <div style={{ background: "#1e293b", borderRadius: "14px", width: "100%", maxWidth: "460px", padding: "30px", color: "#fff", border: "1px solid rgba(255,255,255,0.15)", boxShadow: "0 25px 50px -12px rgba(0,0,0,0.5)", textAlign: "center" }}>
                        <div style={{ fontSize: "2.8rem", marginBottom: "12px" }}>🔐</div>
                        <h2 style={{ color: "#fff", fontSize: "1.4rem", margin: "0 0 10px", fontWeight: "bold" }}>Cambiar contraseña</h2>
                        <p style={{ color: "#94a3b8", fontSize: "0.95rem", lineHeight: "1.5", marginBottom: "24px" }}>
                            Por seguridad, debés crear una nueva contraseña antes de continuar a tu panel de alumno.
                        </p>

                        {mustChangeError && (
                            <div style={{ background: "rgba(239, 68, 68, 0.2)", color: "#fca5a5", border: "1px solid rgba(239, 68, 68, 0.4)", padding: "10px", borderRadius: "8px", marginBottom: "18px", fontSize: "0.85rem", textAlign: "left" }}>
                                {mustChangeError}
                            </div>
                        )}

                        <form onSubmit={handleChangeInitialPassword} style={{ textAlign: "left" }}>
                            <div style={{ marginBottom: "16px" }}>
                                <label style={{ display: "block", fontSize: "0.85rem", color: "#cbd5e1", marginBottom: "6px" }}>
                                    Nueva contraseña:
                                </label>
                                <input
                                    type="password"
                                    required
                                    placeholder="Ingresá tu nueva clave"
                                    value={mustChangeNewPassword}
                                    onChange={(e) => setMustChangeNewPassword(e.target.value)}
                                    style={{ width: "100%", padding: "12px 14px", borderRadius: "8px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff", fontSize: "0.95rem" }}
                                />
                            </div>

                            <div style={{ marginBottom: "24px" }}>
                                <label style={{ display: "block", fontSize: "0.85rem", color: "#cbd5e1", marginBottom: "6px" }}>
                                    Repetir contraseña:
                                </label>
                                <input
                                    type="password"
                                    required
                                    placeholder="Reingresá tu nueva clave"
                                    value={mustChangeConfirmPassword}
                                    onChange={(e) => setMustChangeConfirmPassword(e.target.value)}
                                    style={{ width: "100%", padding: "12px 14px", borderRadius: "8px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff", fontSize: "0.95rem" }}
                                />
                            </div>

                            <button
                                type="submit"
                                disabled={mustChangeLoading}
                                style={{ width: "100%", padding: "12px", borderRadius: "8px", border: "none", background: "#2563eb", color: "#fff", fontSize: "1rem", fontWeight: "bold", cursor: "pointer", transition: "background 0.2s" }}
                            >
                                {mustChangeLoading ? "Guardando..." : "CAMBIAR CONTRASEÑA"}
                            </button>
                        </form>
                    </div>
                </div>
            )}
        </div>
    );
}
