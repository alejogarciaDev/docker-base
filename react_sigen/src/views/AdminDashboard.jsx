import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

const SUPABASE_URL = "https://ajqcibpkafteyckevkbu.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_pd_GawxP4O9WZzdYWGINwA_YVbXlW4Z";

export default function AdminDashboard() {
    // Normalizar años a número entero (ej: "1ro" -> 1, "2do" -> 2)
    const parseAnioToInt = (anioVal) => {
        if (!anioVal) return 0;
        const str = String(anioVal).toLowerCase().trim();
        if (str.startsWith("1")) return 1;
        if (str.startsWith("2")) return 2;
        if (str.startsWith("3")) return 3;
        if (str.startsWith("4")) return 4;
        if (str.startsWith("5")) return 5;
        if (str.startsWith("6")) return 6;
        if (str.startsWith("7")) return 7;
        return parseInt(str) || 0;
    };

    const mapAnioToSuffix = (anioVal) => {
        const a = parseInt(anioVal);
        if (a === 1) return "1ro";
        if (a === 2) return "2do";
        if (a === 3) return "3ro";
        if (a === 4) return "4to";
        if (a === 5) return "5to";
        if (a === 6) return "6to";
        if (a === 7) return "7mo";
        return String(anioVal);
    };

    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("usuarios");

    // General institutional states
    const [users, setUsers] = useState([]);
    const [roles, setRoles] = useState([]);
    const [courses, setCourses] = useState([]);
    const [materiasEstandar, setMateriasEstandar] = useState([]);
    const [profesores, setProfesores] = useState([]);

    // Profile state
    const [profileName, setProfileName] = useState("");
    const [profileApellido, setProfileApellido] = useState("");
    const [profileDni, setProfileDni] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");
    const [adminInfo, setAdminInfo] = useState(null);

    // User Tab Filter state
    const [roleFilter, setRoleFilter] = useState("todos");

    // Forms: Create User
    const [newNombre, setNewNombre] = useState("");
    const [newApellido, setNewApellido] = useState("");
    const [newDni, setNewDni] = useState("");
    const [newEmail, setNewEmail] = useState("");
    const [newPasswordUser, setNewPasswordUser] = useState("");
    const [newRole, setNewRole] = useState("");

    // Forms: Create Standard Subject
    const [estandarAnio, setEstandarAnio] = useState("1");
    const [estandarNombre, setEstandarNombre] = useState("");

    // Forms: Course Folder Detail
    const [selectedAnio, setSelectedAnio] = useState(null); // e.g. 1, 2, 3...
    const [newCursoDivision, setNewCursoDivision] = useState("");
    const [newCursoTurno, setNewCursoTurno] = useState("Mañana");

    // Modal: User Edit
    const [isEditModalOpen, setIsEditModalOpen] = useState(false);
    const [editingUser, setEditingUser] = useState(null);
    const [editNombre, setEditNombre] = useState("");
    const [editApellido, setEditApellido] = useState("");
    const [editDni, setEditDni] = useState("");
    const [editEmail, setEditEmail] = useState("");
    const [editPassword, setEditPassword] = useState("");
    const [editRole, setEditRole] = useState("");

    // Modal: User Access (allowed dashboards)
    const [isAccessModalOpen, setIsAccessModalOpen] = useState(false);
    const [accessUser, setAccessUser] = useState(null);
    const [allowedPanels, setAllowedPanels] = useState({
        alumno: false,
        preceptor: false,
        profesor: false,
        ofalumnos: false,
        biblioteca: false,
        panol: false,
        admin: false
    });

    // Modal: Course Subject Manager
    const [isCursoGestorOpen, setIsCursoGestorOpen] = useState(false);
    const [selectedCurso, setSelectedCurso] = useState(null);
    const [cursoMaterias, setCursoMaterias] = useState([]);
    const [newCursoMateriaNombre, setNewCursoMateriaNombre] = useState("");
    const [newCursoMateriaProfesor, setNewCursoMateriaProfesor] = useState("");

    // Feedback messages
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadData();
    }, []);

    const loadData = async () => {
        try {
            const user = JSON.parse(localStorage.getItem("user") || "{}");
            const u = await apiFetch("/users");
            setUsers(u);
            const r = await apiFetch("/roles/");
            setRoles(r);
            const c = await apiFetch("/cursos/");
            setCourses(c);

            const mEst = await apiFetch("/campus/materias-estandar/");
            setMateriasEstandar(mEst);

            // Cargar profesores para selects de asignación
            const profs = u.filter(usr => usr.role_id === 5 || usr.role_name === "profesor");
            setProfesores(profs);

            // Rellenar datos del administrador
            const currentAdmin = u.find(x => x.id === user.id);
            if (currentAdmin) {
                setAdminInfo(currentAdmin);
                const nameParts = currentAdmin.name ? currentAdmin.name.split(" ") : ["", ""];
                setProfileName(nameParts[0] || "");
                setProfileApellido(nameParts.slice(1).join(" ") || "");
                setProfileDni(currentAdmin.dni || "");
            }
        } catch (e) {
            console.error("Error cargando administración institucional:", e);
        }
    };

    // --- ACCIONES DE USUARIO ---
    const handleCreateUser = async (e) => {
        e.preventDefault();
        if (!newNombre || !newApellido || !newRole) return;
        setMsg({ text: "Sincronizando y creando usuario...", type: "info" });

        try {
            // 1. Crear en base de datos local
            const createdLocal = await apiFetch("/users", {
                method: "POST",
                body: JSON.stringify({
                    name: `${newNombre} ${newApellido}`,
                    email: newEmail,
                    password: newPasswordUser,
                    role_id: parseInt(newRole)
                })
            });

            // 2. Registro centralizado en Supabase
            try {
                const roleObj = roles.find(r => r.id === parseInt(newRole));
                const roleName = (roleObj ? roleObj.name : '').toLowerCase();
                const isStudent = roleName === 'alumno';
                const schoolId = parseInt(selectedSchoolId || localStorage.getItem("selected_school_id") || "2");
                const targetTable = isStudent ? 'alumnos' : `perfiles_escuela_${schoolId}`;

                const payload = isStudent ? {
                    nombre_completo: `${newNombre} ${newApellido}`.trim() || newEmail.split('@')[0],
                    apellido: newApellido,
                    dni: newDni,
                    correo_electronico: newEmail,
                    contrasena: newPasswordUser,
                    escuela_id: schoolId
                } : {
                    nombre_completo: `${newNombre} ${newApellido}`.trim() || newEmail.split('@')[0],
                    correo_electronico: newEmail,
                    contrasena: newPasswordUser,
                    dni: newDni,
                    rol: roleObj ? roleObj.name : 'panol'
                };

                const supaServiceKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFqcWNpYnBrYWZ0ZXlja2V2a2J1Iiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc4MTcwOTUyOCwiZXhwIjoyMDk3Mjg1NTI4fQ.eJpUsudaoJwRADKHSKpoV1G2-qNt9HzLpHSA-W8OnHo";
                await fetch(`${SUPABASE_URL}/rest/v1/${targetTable}`, {
                    method: "POST",
                    headers: {
                        "apikey": supaServiceKey,
                        "Authorization": `Bearer ${supaServiceKey}`,
                        "Content-Type": "application/json",
                        "Prefer": "return=minimal"
                    },
                    body: JSON.stringify(payload)
                });
            } catch (supErr) {
                console.warn("Fallo sincronización Supabase:", supErr);
            }

            setMsg({ text: "✓ Usuario registrado y sincronizado con éxito.", type: "success" });
            setNewNombre("");
            setNewApellido("");
            setNewDni("");
            setNewEmail("");
            setNewPasswordUser("");
            setNewRole("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleOpenEditUser = (usr) => {
        setEditingUser(usr);
        const nameParts = usr.name ? usr.name.split(" ") : ["", ""];
        setEditNombre(nameParts[0] || "");
        setEditApellido(nameParts.slice(1).join(" ") || "");
        setEditDni(usr.dni || "");
        setEditEmail(usr.email || "");
        setEditPassword("");
        setEditRole(usr.role_id || "");
        setIsEditModalOpen(true);
    };

    const handleSaveEditUser = async (e) => {
        e.preventDefault();
        if (!editingUser) return;
        setMsg({ text: "Guardando cambios...", type: "info" });

        try {
            const payload = {
                name: `${editNombre} ${editApellido}`,
                email: editEmail,
                role_id: parseInt(editRole)
            };
            if (editPassword) payload.password = editPassword;

            await apiFetch(`/users/${editingUser.id}`, {
                method: "PUT",
                body: JSON.stringify(payload)
            });

            // Sincronizar Supabase
            try {
                const supPayload = {
                    nombre: editNombre,
                    apellido: editApellido,
                    dni: editDni,
                    correo_electronico: editEmail,
                    rol: parseInt(editRole)
                };
                await fetch(`${SUPABASE_URL}/rest/v1/alumnos?correo_electronico=eq.${encodeURIComponent(editingUser.email)}`, {
                    method: "PATCH",
                    headers: {
                        "apikey": SUPABASE_ANON_KEY,
                        "Authorization": `Bearer ${SUPABASE_ANON_KEY}`,
                        "Content-Type": "application/json"
                    },
                    body: JSON.stringify(supPayload)
                });
            } catch (supErr) {
                console.warn("Fallo parche Supabase:", supErr);
            }

            setMsg({ text: "✓ Cambios de usuario aplicados.", type: "success" });
            setIsEditModalOpen(false);
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleOpenAccessUser = (usr) => {
        setAccessUser(usr);
        const userPanels = usr.mis_dashboards || [];
        setAllowedPanels({
            alumno: userPanels.includes("alumno"),
            preceptor: userPanels.includes("preceptor"),
            profesor: userPanels.includes("profesor"),
            ofalumnos: userPanels.includes("ofalumnos"),
            biblioteca: userPanels.includes("biblioteca"),
            panol: userPanels.includes("panol"),
            admin: userPanels.includes("admin")
        });
        setIsAccessModalOpen(true);
    };

    const handleSaveAccessUser = async (e) => {
        e.preventDefault();
        if (!accessUser) return;
        setMsg({ text: "Aplicando accesos...", type: "info" });

        try {
            const selected = Object.keys(allowedPanels).filter(k => allowedPanels[k]);
            await apiFetch(`/users/${accessUser.id}/dashboards`, {
                method: "PUT",
                body: JSON.stringify({ dashboards: selected })
            });

            setMsg({ text: "✓ Permisos de accesos guardados.", type: "success" });
            setIsAccessModalOpen(false);
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleDeleteUser = async (userId, emailVal) => {
        if (!confirm(`¿Está seguro de eliminar al usuario ${emailVal}?`)) return;
        setMsg({ text: "Eliminando...", type: "info" });

        try {
            await apiFetch(`/users/${userId}`, { method: "DELETE" });

            try {
                await fetch(`${SUPABASE_URL}/rest/v1/alumnos?correo_electronico=eq.${encodeURIComponent(emailVal)}`, {
                    method: "DELETE",
                    headers: {
                        "apikey": SUPABASE_ANON_KEY,
                        "Authorization": `Bearer ${SUPABASE_ANON_KEY}`
                    }
                });
            } catch (supErr) {
                console.warn("Fallo borrado Supabase:", supErr);
            }

            setMsg({ text: "✓ Usuario eliminado con éxito.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE MATERIAS ESTÁNDAR ---
    const handleCreateMateriaEstandar = async (e) => {
        e.preventDefault();
        if (!estandarNombre) return;
        setMsg({ text: "Creando plantilla de materia...", type: "info" });

        try {
            await apiFetch("/campus/materias-estandar/", {
                method: "POST",
                body: JSON.stringify({
                    anio: parseInt(estandarAnio),
                    nombre: estandarNombre
                })
            });
            setMsg({ text: "✓ Materia estándar registrada.", type: "success" });
            setEstandarNombre("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleDeleteMateriaEstandar = async (materiaId) => {
        try {
            await apiFetch(`/campus/materias-estandar/${materiaId}`, { method: "DELETE" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleVaciarPlantilla = async (anioVal) => {
        if (!confirm(`¿Vaciar todas las materias estándar de ${anioVal}° Año?`)) return;
        try {
            const anioMaterias = materiasEstandar.filter(x => x.anio === anioVal);
            for (let m of anioMaterias) {
                await apiFetch(`/campus/materias-estandar/${m.id}`, { method: "DELETE" });
            }
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleAplicarPlantillaAlAnio = async () => {
        if (!selectedAnio) return;
        setMsg({ text: "Aplicando materias estándar a todos los cursos...", type: "info" });

        try {
            const anioCursos = courses.filter(c => parseAnioToInt(c.anio) === selectedAnio);
            const plantillas = materiasEstandar.filter(m => m.anio === selectedAnio);

            for (let c of anioCursos) {
                for (let p of plantillas) {
                    // Evitar duplicados
                    await apiFetch("/materias/", {
                        method: "POST",
                        body: JSON.stringify({
                            nombre: p.nombre,
                            curso_id: c.id
                        })
                    }).catch(() => {});
                }
            }
            setMsg({ text: `✓ Materias estándar aplicadas a los cursos de ${selectedAnio}° Año.`, type: "success" });
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE DIVISIONES / CURSOS ---
    const handleCreateCurso = async (e) => {
        e.preventDefault();
        if (!newCursoDivision || !selectedAnio) return;
        setMsg({ text: "Creando curso...", type: "info" });

        try {
            const anioStr = mapAnioToSuffix(selectedAnio);
            await apiFetch("/cursos/", {
                method: "POST",
                body: JSON.stringify({
                    nombre: `${anioStr} ${newCursoDivision}`,
                    anio: anioStr,
                    division: newCursoDivision,
                    turno: newCursoTurno
                })
            });
            setMsg({ text: "✓ Curso creado con éxito.", type: "success" });
            setNewCursoDivision("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleOpenCursoGestor = async (curso) => {
        setSelectedCurso(curso);
        setIsCursoGestorOpen(true);
        try {
            const allMaterias = await apiFetch("/materias/");
            const filtered = allMaterias.filter(m => m.curso_id === curso.id);
            setCursoMaterias(filtered);
        } catch (err) {
            console.error("Error al cargar materias del curso:", err);
        }
    };

    const handleAddMateriaToCurso = async (e) => {
        e.preventDefault();
        if (!newCursoMateriaNombre || !selectedCurso) return;

        try {
            const created = await apiFetch("/materias/", {
                method: "POST",
                body: JSON.stringify({
                    nombre: newCursoMateriaNombre,
                    curso_id: selectedCurso.id
                })
            });

            if (newCursoMateriaProfesor) {
                await apiFetch(`/materias/${created.id}/profesor`, {
                    method: "PUT",
                    body: JSON.stringify({ profesor_id: parseInt(newCursoMateriaProfesor) })
                });
            }

            setNewCursoMateriaNombre("");
            setNewCursoMateriaProfesor("");
            handleOpenCursoGestor(selectedCurso); // Recargar
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleAssignTeacher = async (materiaId, profId) => {
        try {
            await apiFetch(`/materias/${materiaId}/profesor`, {
                method: "PUT",
                body: JSON.stringify({ profesor_id: parseInt(profId) })
            });
            handleOpenCursoGestor(selectedCurso);
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleDeleteMateriaFromCurso = async (materiaId) => {
        try {
            await apiFetch(`/materias/${materiaId}`, { method: "DELETE" });
            handleOpenCursoGestor(selectedCurso);
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE PERFIL ---
    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        if (!adminInfo) return;
        setLoading(true);
        setMsg({ text: "Actualizando datos...", type: "info" });

        try {
            await apiFetch(`/users/${adminInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    name: `${profileName} ${profileApellido}`,
                    dni: profileDni
                })
            });
            setMsg({ text: "✓ Perfil actualizado con éxito.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const handleChangePassword = async (e) => {
        e.preventDefault();
        setLoading(true);
        setMsg({ text: "Cambiando contraseña...", type: "info" });

        try {
            await apiFetch("/auth/me/change-password", {
                method: "PUT",
                body: JSON.stringify({
                    old_password: oldPassword,
                    new_password: newPassword
                })
            });
            setMsg({ text: "✓ Contraseña actualizada con éxito.", type: "success" });
            setOldPassword("");
            setNewPassword("");
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    // --- FILTRADO DE USUARIOS ---
    const filteredUsers = users.filter(usr => {
        if (roleFilter === "todos") return true;
        return usr.role_id === parseInt(roleFilter);
    });

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Administración Central" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} onProfileClick={() => setActiveTab("perfil")} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                
                {/* Tabs de Configuración */}
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "usuarios" ? "active" : ""} onClick={() => setActiveTab("usuarios")}>
                        👥 Usuarios y Roles
                    </button>
                    <button className={activeTab === "cursos" ? "active" : ""} onClick={() => { setActiveTab("cursos"); setSelectedAnio(null); }}>
                        📁 Carpetas de Cursos por Año
                    </button>
                    <button className={activeTab === "plantilla" ? "active" : ""} onClick={() => setActiveTab("plantilla")}>
                        📋 Plantilla de Materias Estándar
                    </button>
                    <button className={activeTab === "perfil" ? "active" : ""} onClick={() => setActiveTab("perfil")}>
                        👤 Mi Perfil
                    </button>
                </div>

                {msg.text && (
                    <div className={`alert alert-${msg.type}`} style={{ marginBottom: "20px" }}>
                        {msg.text}
                    </div>
                )}

                {/* TAB 1: USUARIOS Y ROLES */}
                {activeTab === "usuarios" && (
                    <div style={{ display: "flex", flexDirection: "column", gap: "20px" }}>
                        {/* Formulario de Alta */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Crear Nuevo Usuario (Sincronizado con Supabase)</h3>
                            <form onSubmit={handleCreateUser} style={{ marginTop: "15px" }}>
                                <div style={{ display: "flex", gap: "12px", flexWrap: "wrap", marginBottom: "12px" }}>
                                    <input type="text" className="profile-input" style={{ flex: 1 }} placeholder="Nombre" value={newNombre} onChange={e => setNewNombre(e.target.value)} required />
                                    <input type="text" className="profile-input" style={{ flex: 1 }} placeholder="Apellido" value={newApellido} onChange={e => setNewApellido(e.target.value)} required />
                                    <input type="text" className="profile-input" style={{ flex: 1 }} placeholder="Número de DNI" value={newDni} onChange={e => setNewDni(e.target.value)} required />
                                </div>
                                <div style={{ display: "flex", gap: "12px", flexWrap: "wrap", alignItems: "center" }}>
                                    <input type="email" className="profile-input" style={{ flex: 2 }} placeholder="Correo electrónico" value={newEmail} onChange={e => setNewEmail(e.target.value)} required />
                                    <input type="password" className="profile-input" style={{ flex: 1 }} placeholder="Contraseña" value={newPasswordUser} onChange={e => setNewPasswordUser(e.target.value)} required />
                                    <select className="profile-input" style={{ flex: 1 }} value={newRole} onChange={e => setNewRole(e.target.value)} required>
                                        <option value="">Seleccionar rol</option>
                                        {roles.filter(r => r.name !== "alumno").map(r => (
                                            <option key={r.id} value={r.id}>{r.name}</option>
                                        ))}
                                    </select>
                                    <button type="submit" className="profile-btn-primary" style={{ flex: 1, minWidth: "140px" }}>➕ Crear Personal</button>
                                </div>
                                <div style={{ marginTop: "8px", fontSize: "0.8rem", color: "var(--text-muted)" }}>
                                    ℹ️ El alta, pre-registro y gestión de alumnos se realiza exclusivamente desde el <strong>Dashboard de Secretaría</strong>.
                                </div>
                            </form>
                        </div>

                        {/* Listado y Filtros */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Usuarios Registrados</h3>
                            <p style={{ color: "var(--text-muted)", marginBottom: "16px" }}>Filtre los usuarios por su rol institucional:</p>
                            
                            <div className="campus-tabs" style={{ marginBottom: "20px", fontSize: "0.85rem", background: "rgba(0,0,0,0.15)", padding: "4px", borderRadius: "8px" }}>
                                <button className={roleFilter === "todos" ? "active" : ""} onClick={() => setRoleFilter("todos")}>Todos</button>
                                <button className={roleFilter === "9" || roleFilter === "1" ? "active" : ""} onClick={() => setRoleFilter("9")}>🏛️ Secretaría</button>
                                <button className={roleFilter === "5" ? "active" : ""} onClick={() => setRoleFilter("5")}>👨‍🏫 Profesores</button>
                                <button className={roleFilter === "3" ? "active" : ""} onClick={() => setRoleFilter("3")}>📋 Preceptores</button>
                                <button className={roleFilter === "2" ? "active" : ""} onClick={() => setRoleFilter("2")}>🔧 Pañol</button>
                                <button className={roleFilter === "6" ? "active" : ""} onClick={() => setRoleFilter("6")}>⚙️ Admins</button>
                            </div>

                            <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(280px, 1fr))", gap: "15px" }}>
                                {filteredUsers.map(u => (
                                    <div key={u.id} className="user-card" style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "10px", padding: "16px", display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                                        <div>
                                            <h4 style={{ margin: 0, color: "#fff" }}>{u.name}</h4>
                                            <p style={{ margin: "4px 0 0 0", fontSize: "0.85rem", color: "var(--text-muted)" }}><strong>Email:</strong> {u.email}</p>
                                            <p style={{ margin: "2px 0 0 0", fontSize: "0.85rem", color: "var(--text-muted)" }}><strong>DNI:</strong> {u.dni || "Sin registrar"}</p>
                                            <span style={{ display: "inline-block", background: "rgba(243,156,18,0.15)", color: "#f39c12", padding: "2px 8px", borderRadius: "6px", fontSize: "0.75rem", fontWeight: "bold", marginTop: "8px" }}>
                                                {roles.find(r => r.id === u.role_id)?.name || "USUARIO"}
                                            </span>
                                            <div style={{ marginTop: "10px", fontSize: "0.75rem", color: "var(--text-muted)" }}>
                                                <strong>Paneles:</strong> {u.mis_dashboards ? u.mis_dashboards.join(", ") : "Ninguno"}
                                            </div>
                                        </div>
                                        <div style={{ display: "flex", gap: "8px", marginTop: "15px" }}>
                                            <button onClick={() => handleOpenEditUser(u)} className="btn btn-secondary" style={{ padding: "4px 10px", fontSize: "0.75rem", background: "rgba(243,156,18,0.15)", color: "#f39c12" }}>✏️ Editar</button>
                                            <button onClick={() => handleOpenAccessUser(u)} className="btn btn-secondary" style={{ padding: "4px 10px", fontSize: "0.75rem", background: "rgba(59,130,246,0.15)", color: "#3b82f6" }}>🔑 Accesos</button>
                                            <button onClick={() => handleDeleteUser(u.id, u.email)} className="btn btn-secondary" style={{ padding: "4px 10px", fontSize: "0.75rem", background: "rgba(239,68,68,0.15)", color: "#ef4444" }}>🗑️ Eliminar</button>
                                        </div>
                                    </div>
                                ))}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 2: CARPETAS DE CURSOS POR AÑO */}
                {activeTab === "cursos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        {!selectedAnio ? (
                            <>
                                <h3>Carpetas Institucionales por Año Lectivo</h3>
                                <p style={{ color: "var(--text-muted)", marginBottom: "20px" }}>Seleccione una carpeta de año para gestionar sus divisiones y materias asociadas:</p>
                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(260px, 1fr))", gap: "20px" }}>
                                    {[1, 2, 3, 4, 5, 6, 7].map(anioNum => {
                                        const count = courses.filter(c => parseAnioToInt(c.anio) === anioNum).length;
                                        return (
                                            <div 
                                                key={anioNum} 
                                                className="folder-card" 
                                                onClick={() => setSelectedAnio(anioNum)}
                                                style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "12px", padding: "25px", textAlign: "center", cursor: "pointer" }}
                                            >
                                                <span style={{ fontSize: "3rem" }}>📁</span>
                                                <h4 style={{ margin: "12px 0 6px 0", color: "#fff", fontWeight: "bold", fontSize: "1.1rem" }}>{anioNum}° Año Lectivo</h4>
                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>{count} División(es) registrada(s)</span>
                                            </div>
                                        );
                                    })}
                                </div>
                            </>
                        ) : (
                            // DETALLE DE LA CARPETA
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <h3 style={{ color: "#fff", margin: 0 }}>📁 Cursos de {selectedAnio}° Año</h3>
                                    <button className="btn btn-secondary" onClick={() => setSelectedAnio(null)}>⬅ Volver a Carpetas</button>
                                </div>

                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                                    {/* Crear Curso */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                        <h4>➕ Crear Nuevo Curso en este Año</h4>
                                        <form onSubmit={handleCreateCurso} style={{ marginTop: "15px" }}>
                                            <div style={{ marginBottom: "15px" }}>
                                                <label style={{ display: "block", marginBottom: "6px" }}>División / Orientación</label>
                                                <input type="text" className="profile-input" value={newCursoDivision} onChange={e => setNewCursoDivision(e.target.value)} placeholder="Ej: A, B, 1ª Electrónica" required />
                                            </div>
                                            <div style={{ marginBottom: "20px" }}>
                                                <label style={{ display: "block", marginBottom: "6px" }}>Turno</label>
                                                <select className="profile-input" value={newCursoTurno} onChange={e => setNewCursoTurno(e.target.value)} required>
                                                    <option value="Mañana">Mañana</option>
                                                    <option value="Tarde">Tarde</option>
                                                    <option value="Noche">Noche</option>
                                                </select>
                                            </div>
                                            <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Crear División / Curso</button>
                                        </form>

                                        <div style={{ marginTop: "24px", borderTop: "1px solid rgba(255,255,255,0.05)", paddingTop: "16px" }}>
                                            <h4>⚡ Plantilla y Automatización</h4>
                                            <p style={{ fontSize: "0.85rem", color: "var(--text-muted)", marginBottom: "12px" }}>Aplica las materias estándar cargadas en la plantilla a este curso:</p>
                                            <button className="btn btn-secondary" onClick={handleAplicarPlantillaAlAnio} style={{ width: "100%" }}>⚡ Aplicar Materias Estándar del Año</button>
                                        </div>
                                    </div>

                                    {/* Divisiones Activas */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                        <h4>Divisiones y Cursos Activos</h4>
                                        <div style={{ marginTop: "15px", display: "grid", gap: "10px" }}>
                                            {courses.filter(c => parseAnioToInt(c.anio) === selectedAnio).length === 0 ? (
                                                <p style={{ color: "var(--text-muted)" }}>No hay divisiones registradas en este año.</p>
                                            ) : (
                                                courses.filter(c => parseAnioToInt(c.anio) === selectedAnio).map(c => (
                                                    <div key={c.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                        <div>
                                                            <h4 style={{ margin: 0, color: "#fff" }}>{c.nombre}</h4>
                                                            <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Turno: {c.turno}</span>
                                                        </div>
                                                        <button className="btn btn-primary" onClick={() => handleOpenCursoGestor(c)} style={{ padding: "6px 12px", fontSize: "0.8rem" }}>
                                                            ⚙️ Gestor
                                                        </button>
                                                    </div>
                                                ))
                                            )}
                                        </div>
                                    </div>
                                </div>
                            </div>
                        )}
                    </div>
                )}

                {/* TAB 3: PLANTILLA DE MATERIAS ESTÁNDAR */}
                {activeTab === "plantilla" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        {/* Registrar Materia Estándar */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Agregar Materia Estándar</h3>
                            <form onSubmit={handleCreateMateriaEstandar} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Año Lectivo</label>
                                    <select className="profile-input" value={estandarAnio} onChange={e => setEstandarAnio(e.target.value)} required>
                                        <option value="1">1° Año</option>
                                        <option value="2">2° Año</option>
                                        <option value="3">3° Año</option>
                                        <option value="4">4° Año</option>
                                        <option value="5">5° Año</option>
                                        <option value="6">6° Año</option>
                                        <option value="7">7° Año</option>
                                    </select>
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre de la Materia Base</label>
                                    <input type="text" className="profile-input" value={estandarNombre} onChange={e => setEstandarNombre(e.target.value)} placeholder="Ej: Matemática I, Sistemas Digitales, Taller" required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>📘 Registrar Materia Estándar</button>
                            </form>
                        </div>

                        {/* Listado de Plantillas por Año */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Plantillas de Materias Estándar por Año</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "20px", maxHeight: "600px", overflowY: "auto" }}>
                                {[1, 2, 3, 4, 5, 6, 7].map(anioVal => {
                                    const filteredMats = materiasEstandar.filter(x => x.anio === anioVal);
                                    return (
                                        <div key={anioVal} style={{ borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px" }}>
                                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "10px" }}>
                                                <h4 style={{ margin: 0, color: "#fff" }}>{anioVal}° Año Lectivo</h4>
                                                {filteredMats.length > 0 && (
                                                    <button onClick={() => handleVaciarPlantilla(anioVal)} style={{ background: "none", border: "none", color: "#ef4444", fontSize: "0.8rem", cursor: "pointer" }}>
                                                        🗑️ Vaciar Plantilla
                                                    </button>
                                                )}
                                            </div>
                                            <div style={{ display: "flex", flexWrap: "wrap", gap: "8px" }}>
                                                {filteredMats.length === 0 ? (
                                                    <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>Sin materias plantilla.</span>
                                                ) : (
                                                    filteredMats.map(m => (
                                                        <span key={m.id} style={{ background: "rgba(255,255,255,0.05)", border: "1px solid rgba(255,255,255,0.08)", padding: "4px 10px", borderRadius: "20px", fontSize: "0.8rem", display: "inline-flex", alignItems: "center", gap: "6px" }}>
                                                            {m.nombre}
                                                            <button onClick={() => handleDeleteMateriaEstandar(m.id)} style={{ background: "none", border: "none", color: "#ef4444", cursor: "pointer", fontSize: "0.85rem", padding: 0 }}>×</button>
                                                        </span>
                                                    ))
                                                )}
                                            </div>
                                        </div>
                                    );
                                })}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 4: MI PERFIL (EN BODY) */}
                {activeTab === "perfil" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Editar Datos Personales */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>👤 Mis Datos de Administrador</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Puedes completar o actualizar tus datos escolares aquí.</p>
                            
                            <form onSubmit={handleUpdateProfile}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre</label>
                                    <input type="text" className="profile-input" value={profileName} onChange={e => setProfileName(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Apellido</label>
                                    <input type="text" className="profile-input" value={profileApellido} onChange={e => setProfileApellido(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>DNI</label>
                                    <input type="text" className="profile-input" value={profileDni} onChange={e => setProfileDni(e.target.value)} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                    {loading ? "Guardando..." : "Guardar Cambios"}
                                </button>
                            </form>
                        </div>

                        {/* Modificar Contraseña */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>🔑 Seguridad y Contraseña</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Cambia tu clave de acceso de administrador.</p>

                            <form onSubmit={handleChangePassword}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Contraseña Actual</label>
                                    <input 
                                        type="password" 
                                        className="profile-input" 
                                        value={oldPassword} 
                                        onChange={e => setOldPassword(e.target.value)} 
                                        required 
                                    />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nueva Contraseña</label>
                                    <input 
                                        type="password" 
                                        className="profile-input" 
                                        value={newPassword} 
                                        onChange={e => setNewPassword(e.target.value)} 
                                        minLength={6} 
                                        required 
                                    />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                    {loading ? "Procesando..." : "Actualizar Contraseña"}
                                </button>
                            </form>
                        </div>
                    </div>
                )}

                {/* MODAL 1: EDITAR USUARIO */}
                {isEditModalOpen && (
                    <div className="modal" style={{ display: "flex", alignItems: "center", justifyContent: "center", position: "fixed", top: 0, left: 0, width: "100%", height: "100%", background: "rgba(0,0,0,0.7)", zIndex: 1000 }}>
                        <div className="modal-content" style={{ maxWidth: "520px", width: "90%", background: "var(--card-bg)", padding: "30px", borderRadius: "12px", border: "1px solid rgba(255,255,255,0.05)" }}>
                            <h3 style={{ color: "#fff", marginBottom: "16px" }}>✏️ Editar Información de Usuario</h3>
                            <form onSubmit={handleSaveEditUser}>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Nombre</label>
                                    <input type="text" className="profile-input" value={editNombre} onChange={e => setEditNombre(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Apellido</label>
                                    <input type="text" className="profile-input" value={editApellido} onChange={e => setEditApellido(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>DNI</label>
                                    <input type="text" className="profile-input" value={editDni} onChange={e => setEditDni(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Email</label>
                                    <input type="email" className="profile-input" value={editEmail} onChange={e => setEditEmail(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Nueva Contraseña (Opcional)</label>
                                    <input type="password" className="profile-input" placeholder="Dejar en blanco para mantener" value={editPassword} onChange={e => setEditPassword(e.target.value)} />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Rol Principal</label>
                                    <select className="profile-input" value={editRole} onChange={e => setEditRole(e.target.value)} required>
                                        {roles.map(r => (
                                            <option key={r.id} value={r.id}>{r.name}</option>
                                        ))}
                                    </select>
                                </div>
                                <div style={{ display: "flex", gap: "10px" }}>
                                    <button type="submit" className="profile-btn-primary" style={{ flex: 1 }}>💾 Guardar</button>
                                    <button type="button" className="btn btn-secondary" style={{ flex: 1 }} onClick={() => setIsEditModalOpen(false)}>Cancelar</button>
                                </div>
                            </form>
                        </div>
                    </div>
                )}

                {/* MODAL 2: ASIGNAR ACCESOS A PANELES */}
                {isAccessModalOpen && (
                    <div className="modal" style={{ display: "flex", alignItems: "center", justifyContent: "center", position: "fixed", top: 0, left: 0, width: "100%", height: "100%", background: "rgba(0,0,0,0.7)", zIndex: 1000 }}>
                        <div className="modal-content" style={{ maxWidth: "560px", width: "90%", background: "var(--card-bg)", padding: "30px", borderRadius: "12px", border: "1px solid rgba(255,255,255,0.05)" }}>
                            <h3 style={{ color: "#fff", marginBottom: "8px" }}>🔑 Asignar Paneles y Accesos</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "16px" }}>
                                Seleccione los dashboards a los que <strong>{accessUser?.email}</strong> tendrá autorización de navegación:
                            </p>
                            <form onSubmit={handleSaveAccessUser}>
                                <div style={{ display: "flex", flexDirection: "column", gap: "12px", background: "rgba(255,255,255,0.02)", padding: "16px", borderRadius: "8px", border: "1px solid rgba(255,255,255,0.05)", marginBottom: "20px" }}>
                                    {Object.keys(allowedPanels).map(panelName => (
                                        <label key={panelName} style={{ display: "flex", alignItems: "center", gap: "10px", cursor: "pointer", color: "#fff", textTransform: "capitalize" }}>
                                            <input 
                                                type="checkbox" 
                                                checked={allowedPanels[panelName]} 
                                                onChange={e => setAllowedPanels({ ...allowedPanels, [panelName]: e.target.checked })} 
                                                style={{ width: "16px", height: "16px" }}
                                            />
                                            {panelName === "ofalumnos" ? "📁 Oficina de Alumnos" : 
                                             panelName === "panol" ? "🔧 Pañol y Herramientas" : 
                                             panelName === "biblioteca" ? "📚 Biblioteca Escolar" : 
                                             panelName === "alumno" ? "🎓 Campus Alumno" : 
                                             panelName === "profesor" ? "👨‍🏫 Panel Profesor" : 
                                             panelName === "preceptor" ? "📋 Preceptoría" : 
                                             "⚙️ Panel Administrador"}
                                        </label>
                                    ))}
                                </div>
                                <div style={{ display: "flex", gap: "10px" }}>
                                    <button type="submit" className="profile-btn-primary" style={{ flex: 1 }}>💾 Guardar Permisos</button>
                                    <button type="button" className="btn btn-secondary" style={{ flex: 1 }} onClick={() => setIsAccessModalOpen(false)}>Cancelar</button>
                                </div>
                            </form>
                        </div>
                    </div>
                )}

                {/* MODAL 3: GESTOR DE CURSO (MATERIAS Y PROFESORES) */}
                {isCursoGestorOpen && (
                    <div className="modal" style={{ display: "flex", alignItems: "center", justifyContent: "center", position: "fixed", top: 0, left: 0, width: "100%", height: "100%", background: "rgba(0,0,0,0.7)", zIndex: 1000 }}>
                        <div className="modal-content" style={{ maxWidth: "680px", width: "95%", background: "var(--card-bg)", padding: "30px", borderRadius: "12px", border: "1px solid rgba(255,255,255,0.05)" }}>
                            <h3 style={{ color: "#fff", marginBottom: "6px" }}>Gestión de Curso: {selectedCurso?.nombre}</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "20px" }}>Administre las materias asignadas y sus profesores titulares</p>

                            <div style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", padding: "16px", borderRadius: "8px", marginBottom: "20px" }}>
                                <h4>📘 Agregar Nueva Asignatura</h4>
                                <form onSubmit={handleAddMateriaToCurso} style={{ display: "flex", gap: "10px", marginTop: "10px", flexWrap: "wrap" }}>
                                    <input type="text" className="profile-input" style={{ flex: 2, minWidth: "150px" }} placeholder="Nombre de la materia" value={newCursoMateriaNombre} onChange={e => setNewCursoMateriaNombre(e.target.value)} required />
                                    <select className="profile-input" style={{ flex: 1, minWidth: "150px" }} value={newCursoMateriaProfesor} onChange={e => setNewCursoMateriaProfesor(e.target.value)}>
                                        <option value="">Asignar Profesor (Opcional)</option>
                                        {profesores.map(p => (
                                            <option key={p.id} value={p.id}>{p.name}</option>
                                        ))}
                                    </select>
                                    <button type="submit" className="profile-btn-primary" style={{ flex: 1, minWidth: "120px" }}>➕ Agregar</button>
                                </form>
                            </div>

                            <div style={{ maxHeight: "250px", overflowY: "auto" }}>
                                <table style={{ width: "100%", borderCollapse: "collapse" }}>
                                    <thead>
                                        <tr style={{ textAlign: "left", borderBottom: "1px solid rgba(255,255,255,0.1)" }}>
                                            <th style={{ padding: "8px" }}>Materia</th>
                                            <th style={{ padding: "8px" }}>Profesor Titular</th>
                                            <th style={{ padding: "8px", textAlign: "right" }}>Acciones</th>
                                        </tr>
                                    </thead>
                                    <tbody>
                                        {cursoMaterias.length === 0 ? (
                                            <tr>
                                                <td colSpan="3" style={{ textAlign: "center", color: "var(--text-muted)", padding: "15px" }}>Sin materias asignadas.</td>
                                            </tr>
                                        ) : (
                                            cursoMaterias.map(m => (
                                                <tr key={m.id} style={{ borderBottom: "1px solid rgba(255,255,255,0.05)" }}>
                                                    <td style={{ padding: "8px", color: "#fff" }}>{m.nombre}</td>
                                                    <td style={{ padding: "8px" }}>
                                                        <select 
                                                            className="profile-input" 
                                                            style={{ padding: "4px 8px", fontSize: "0.85rem" }} 
                                                            value={m.profesor_id || ""} 
                                                            onChange={e => handleAssignTeacher(m.id, e.target.value)}
                                                        >
                                                            <option value="">Sin Asignar</option>
                                                            {profesores.map(p => (
                                                                <option key={p.id} value={p.id}>{p.name}</option>
                                                            ))}
                                                        </select>
                                                    </td>
                                                    <td style={{ padding: "8px", textAlign: "right" }}>
                                                        <button onClick={() => handleDeleteMateriaFromCurso(m.id)} className="btn btn-secondary" style={{ padding: "4px 8px", fontSize: "0.75rem", color: "#ef4444", background: "rgba(239,68,68,0.1)" }}>
                                                            Eliminar
                                                        </button>
                                                    </td>
                                                </tr>
                                            ))
                                        )}
                                    </tbody>
                                </table>
                            </div>

                            <div style={{ marginTop: "24px", textAlign: "right" }}>
                                <button className="btn btn-secondary" onClick={() => setIsCursoGestorOpen(false)}>Cerrar</button>
                            </div>
                        </div>
                    </div>
                )}

                
            </main>
            <footer className="footer-react" style={{ marginTop: "40px" }}>
                    <div className="footer-container-react">
                        <div className="footer-section-react">
                            <h4>Sobre nosotros</h4>
                            <p>Plataforma de gestión educativa e institucional - Mi Técnica.</p>
                        </div>
                        <div className="footer-section-react">
                            <h4>Enlaces</h4>
                            <ul>
                                <li><a href="#/login">Inicio / Login</a></li>
                                <li><a href="#/login">Quiénes Somos</a></li>
                                <li><a href="#/politica-privacidad">Política de Privacidad</a></li>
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
        </div>
    );
}
