import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function ProfesorDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("cursos"); // Default to folders
    
    // Core classroom states
    const [profInfo, setProfInfo] = useState(null);
    const [materias, setMaterias] = useState([]);
    const [cursos, setCursos] = useState([]);
    
    // Folder navigation states
    const [selectedCurso, setSelectedCurso] = useState(null);
    const [selectedMateria, setSelectedMateria] = useState(null);
    const [classroomTab, setClassroomTab] = useState("novedades");

    // Dynamic classroom content
    const [tareas, setTareas] = useState([]);
    const [materiales, setMateriales] = useState([]);
    const [entregas, setEntregas] = useState([]);
    const [selectedTareaForEntregas, setSelectedTareaForEntregas] = useState(null);

    // Grading states
    const [gradingScore, setGradingScore] = useState({});
    const [gradingFeedback, setGradingFeedback] = useState({});

    // Profile states
    const [nombre, setNombre] = useState("");
    const [apellido, setApellido] = useState("");
    const [dni, setDni] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");

    // Forms: Create Tarea
    const [newTitle, setNewTitle] = useState("");
    const [newDesc, setNewDesc] = useState("");
    const [newDeadline, setNewDeadline] = useState("");

    // Forms: Create Material
    const [newMaterialTitle, setNewMaterialTitle] = useState("");
    const [newMaterialDesc, setNewMaterialDesc] = useState("");

    // Forms: Create Novedad (Tablón)
    const [newPostText, setNewPostText] = useState("");
    // Pañol tool request states
    const [tools, setTools] = useState([]);
    const [selectedToolId, setSelectedToolId] = useState("");
    const [selectedToolQty, setSelectedToolQty] = useState(1);
    const [myToolOrders, setMyToolOrders] = useState([]);

    const [novedades, setNovedades] = useState([]);

    // Feedback states
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadTeacherData();
    }, []);

    const loadTeacherData = async () => {
        try {
            const user = JSON.parse(localStorage.getItem("user") || "{}");
            setProfInfo(user);

            // Rellenar datos perfil
            const nameParts = user.name ? user.name.split(" ") : ["", ""];
            setNombre(nameParts[0] || "");
            setApellido(nameParts.slice(1).join(" ") || "");
            setDni(user.dni || "");

            // 1. Obtener todas las materias y filtrar las del docente
            const allMaterias = await apiFetch("/materias/");
            const teacherMaterias = allMaterias.filter(m => m.profesor_id === user.id);
            setMaterias(teacherMaterias);

            // 2. Obtener todos los cursos y filtrar los que tienen materias del docente
            const allCursos = await apiFetch("/cursos/");
            const cursoIds = [...new Set(teacherMaterias.map(m => m.curso_id))];
            const teacherCursos = allCursos.filter(c => cursoIds.includes(c.id));
            setCursos(teacherCursos);

            // 3. Cargar tareas y materiales generales
            const t = await apiFetch("/campus/tareas");
            setTareas(t);
            const mat = await apiFetch("/campus/materiales");
            setMateriales(mat);
            try {
                const tl = await apiFetch("/categories/tools");
                setTools(tl);
                const ord = await apiFetch("/orders/my");
                setMyToolOrders(ord);
            } catch (e) {
                console.warn("No se pudieron cargar herramientas/pedidos del docente:", e);
            }

        } catch (e) {
            console.error("Error cargando datos del docente:", e);
        }
    };

    const handleCreateTarea = async (e) => {
        e.preventDefault();
        if (!selectedMateria) return;
        setMsg({ text: "Publicando tarea...", type: "info" });

        try {
            await apiFetch("/campus/tareas", {
                method: "POST",
                body: JSON.stringify({
                    titulo: newTitle,
                    descripcion: newDesc,
                    materia_id: selectedMateria.id,
                    fecha_limite: newDeadline
                })
            });
            setMsg({ text: "✓ Tarea publicada con éxito en el aula.", type: "success" });
            setNewTitle("");
            setNewDesc("");
            setNewDeadline("");
            loadTeacherData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleCreateMaterial = async (e) => {
        e.preventDefault();
        if (!selectedMateria) return;
        setMsg({ text: "Subiendo material...", type: "info" });

        try {
            await apiFetch("/campus/materiales", {
                method: "POST",
                body: JSON.stringify({
                    titulo: newMaterialTitle,
                    descripcion: newMaterialDesc,
                    materia_id: selectedMateria.id
                })
            });
            setMsg({ text: "✓ Material didáctico publicado.", type: "success" });
            setNewMaterialTitle("");
            setNewMaterialDesc("");
            loadTeacherData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleLoadEntregas = async (tarea) => {
        setSelectedTareaForEntregas(tarea);
        try {
            const ent = await apiFetch(`/campus/entregas/tarea/${tarea.id}`);
            setEntregas(ent);
            
            // Inicializar notas/feedback
            const scores = {};
            const comments = {};
            ent.forEach(item => {
                if (item.calificacion) {
                    scores[item.id] = item.calificacion.nota;
                    comments[item.id] = item.calificacion.feedback || "";
                }
            });
            setGradingScore(scores);
            setGradingFeedback(comments);
        } catch (err) {
            console.error("Error al cargar entregas:", err);
            setEntregas([]);
        }
    };

    // FUNCIÓN PARA CALIFICAR ENTREGA DESDE EL CAMPUS
    const handleGradeSubmission = async (entregaId) => {
        const score = parseFloat(gradingScore[entregaId]);
        const feedback = gradingFeedback[entregaId] || "";

        if (isNaN(score)) {
            setMsg({ text: "Por favor, asigne una nota válida (número).", type: "error" });
            return;
        }

        setMsg({ text: "Registrando calificación...", type: "info" });
        try {
            await apiFetch(`/campus/entregas/${entregaId}/calificar`, {
                method: "POST",
                body: JSON.stringify({
                    nota: score,
                    feedback: feedback
                })
            });
            setMsg({ text: "✓ Calificación y devolución asignada con éxito.", type: "success" });
            if (selectedTareaForEntregas) handleLoadEntregas(selectedTareaForEntregas);
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE PERFIL ---
    const handleRequestTool = async (e) => {
        e.preventDefault();
        if (!selectedToolId) return;
        setMsg({ text: "Solicitando préstamo...", type: "info" });
        try {
            await apiFetch("/orders/", {
                method: "POST",
                body: JSON.stringify({
                    items: [
                        {
                            tool_id: parseInt(selectedToolId),
                            quantity: parseInt(selectedToolQty)
                        }
                    ]
                })
            });
            setMsg({ text: "✓ Solicitud de herramienta registrada en el Pañol.", type: "success" });
            setSelectedToolId("");
            setSelectedToolQty(1);
            loadTeacherData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        if (!profInfo) return;
        setLoading(true);
        setMsg({ text: "Actualizando datos...", type: "info" });

        try {
            await apiFetch(`/users/${profInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    name: `${nombre} ${apellido}`,
                    dni
                })
            });
            setMsg({ text: "✓ Perfil actualizado con éxito.", type: "success" });
            loadTeacherData();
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

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Panel Profesor" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} onProfileClick={() => setActiveTab("perfil")} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                
                {/* Tabs Principales */}
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "cursos" ? "active" : ""} onClick={() => { setActiveTab("cursos"); setSelectedCurso(null); setSelectedMateria(null); }}>
                        📁 Mis Cursos y Materias
                    </button>
                    <button className={activeTab === "perfil" ? "active" : ""} onClick={() => setActiveTab("perfil")}>
                        👤 Mi Perfil
                    </button>
                    <button className={activeTab === "panol" ? "active" : ""} onClick={() => setActiveTab("panol")}>
                        🔧 Pedir Herramientas (Pañol)
                    </button>
                </div>

                {msg.text && (
                    <div className={`alert alert-${msg.type}`} style={{ marginBottom: "20px" }}>
                        {msg.text}
                    </div>
                )}

                {/* VISTA 1: NAVEGACIÓN EN CARPETAS */}
                {activeTab === "cursos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        
                        {/* NIVEL 1: CARPETAS DE CURSOS */}
                        {!selectedCurso && !selectedMateria && (
                            <>
                                <h3>Carpetas de Cursos Asignados</h3>
                                <p style={{ color: "var(--text-muted)", marginBottom: "20px" }}>Seleccione un curso para ver sus asignaturas:</p>
                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(220px, 1fr))", gap: "20px" }}>
                                    {cursos.length === 0 ? (
                                        <p style={{ color: "var(--text-muted)" }}>No tiene cursos asignados como docente titular.</p>
                                    ) : (
                                        cursos.map(c => (
                                            <div 
                                                key={c.id} 
                                                className="folder-card" 
                                                onClick={() => setSelectedCurso(c)}
                                                style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "12px", padding: "25px", textAlign: "center", cursor: "pointer" }}
                                            >
                                                <span style={{ fontSize: "3rem" }}>📁</span>
                                                <h4 style={{ margin: "12px 0 6px 0", color: "#fff" }}>{c.nombre}</h4>
                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Ver asignaturas ➔</span>
                                            </div>
                                        ))
                                    )}
                                </div>
                            </>
                        )}

                        {/* NIVEL 2: MATERIAS DENTRO DEL CURSO */}
                        {selectedCurso && !selectedMateria && (
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <div>
                                        <h3 style={{ color: "#fff", margin: 0 }}>📁 Asignaturas en {selectedCurso.nombre}</h3>
                                        <span style={{ color: "var(--text-muted)", fontSize: "0.85rem" }}>Seleccione una materia para abrir su aula:</span>
                                    </div>
                                    <button className="btn btn-secondary" onClick={() => setSelectedCurso(null)}>⬅ Volver a Cursos</button>
                                </div>

                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(220px, 1fr))", gap: "20px" }}>
                                    {materias.filter(m => m.curso_id === selectedCurso.id).map(m => (
                                        <div 
                                            key={m.id} 
                                            className="folder-card" 
                                            onClick={() => setSelectedMateria(m)}
                                            style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "12px", padding: "20px", cursor: "pointer" }}
                                        >
                                            <span style={{ fontSize: "2.5rem" }}>📘</span>
                                            <h4 style={{ margin: "10px 0 4px 0", color: "#fff" }}>{m.nombre}</h4>
                                            <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Gestionar Aula ➔</span>
                                        </div>
                                    ))}
                                </div>
                            </div>
                        )}

                        {/* NIVEL 3: AULA VIRTUAL (VIRTUAL CLASSROOM) */}
                        {selectedMateria && (
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <div>
                                        <h2 style={{ color: "#fff", margin: 0 }}>📘 {selectedMateria.nombre}</h2>
                                        <span style={{ color: "var(--text-muted)", fontSize: "0.85rem" }}>Curso: {selectedCurso?.nombre} | Gestión de Aula</span>
                                    </div>
                                    <button className="btn btn-secondary" onClick={() => { setSelectedMateria(null); setSelectedTareaForEntregas(null); }}>⬅ Volver a Materias</button>
                                </div>

                                <div className="campus-tabs" style={{ marginBottom: "20px", background: "rgba(0,0,0,0.2)", padding: "4px", borderRadius: "8px" }}>
                                    <button className={classroomTab === "novedades" ? "active" : ""} onClick={() => setClassroomTab("novedades")}>
                                        📢 Novedades y Tablón
                                    </button>
                                    <button className={classroomTab === "tareas" ? "active" : ""} onClick={() => setClassroomTab("tareas")}>
                                        📝 Publicar / Ver Tareas
                                    </button>
                                    <button className={classroomTab === "materiales" ? "active" : ""} onClick={() => setClassroomTab("materiales")}>
                                        📚 Guías y Materiales
                                    </button>
                                </div>

                                {/* TAB LA CLASE: NOVEDADES */}
                                {classroomTab === "novedades" && (
                                    <div>
                                        <h3>Tablón de Anuncios y Novedades</h3>
                                        <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Publica avisos o novedades que verán todos los alumnos del curso.</p>
                                        
                                        <div style={{ padding: "15px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", marginBottom: "20px" }}>
                                            <textarea 
                                                className="profile-input" 
                                                placeholder="Escribe un anuncio para la clase..." 
                                                style={{ height: "70px", resize: "none" }}
                                                value={newPostText}
                                                onChange={e => setNewPostText(e.target.value)}
                                            ></textarea>
                                            <button 
                                                onClick={() => {
                                                    if (!newPostText) return;
                                                    setNovedades([{ id: Date.now(), text: newPostText, date: new Date().toLocaleDateString() }, ...novedades]);
                                                    setNewPostText("");
                                                }}
                                                className="profile-btn-primary" 
                                                style={{ marginTop: "10px", width: "100%" }}
                                            >
                                                Publicar Anuncio
                                            </button>
                                        </div>

                                        <div style={{ display: "grid", gap: "12px" }}>
                                            {novedades.length === 0 ? (
                                                <p style={{ color: "var(--text-muted)" }}>No hay anuncios publicados en el tablón de esta materia.</p>
                                            ) : (
                                                novedades.map(nov => (
                                                    <div key={nov.id} style={{ padding: "15px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                                        <span style={{ fontSize: "0.75rem", color: "var(--text-muted)", display: "block" }}>Publicado el {nov.date} por Docente</span>
                                                        <p style={{ margin: "5px 0 0 0", color: "#fff" }}>{nov.text}</p>
                                                    </div>
                                                ))
                                            )}
                                        </div>
                                    </div>
                                )}

                                {/* TAB LA CLASE: TAREAS */}
                                {classroomTab === "tareas" && (
                                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                                        {/* Crear Tarea */}
                                        <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <h4>➕ Publicar Nueva Tarea</h4>
                                            <form onSubmit={handleCreateTarea} style={{ marginTop: "15px" }}>
                                                <div style={{ marginBottom: "12px" }}>
                                                    <label style={{ display: "block", marginBottom: "4px" }}>Título</label>
                                                    <input type="text" className="profile-input" value={newTitle} onChange={e => setNewTitle(e.target.value)} required />
                                                </div>
                                                <div style={{ marginBottom: "12px" }}>
                                                    <label style={{ display: "block", marginBottom: "4px" }}>Consigna / Contenido</label>
                                                    <textarea className="profile-input" style={{ height: "80px", resize: "none" }} value={newDesc} onChange={e => setNewDesc(e.target.value)} required></textarea>
                                                </div>
                                                <div style={{ marginBottom: "15px" }}>
                                                    <label style={{ display: "block", marginBottom: "4px" }}>Fecha Límite</label>
                                                    <input type="date" className="profile-input" value={newDeadline} onChange={e => setNewDeadline(e.target.value)} required />
                                                </div>
                                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Publicar Tarea</button>
                                            </form>
                                        </div>

                                        {/* Listado de Tareas de esta Asignatura */}
                                        <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <h4>Tareas Publicadas</h4>
                                            <div style={{ marginTop: "15px", display: "grid", gap: "10px" }}>
                                                {tareas.filter(t => t.materia_id === selectedMateria.id).length === 0 ? (
                                                    <p style={{ color: "var(--text-muted)" }}>No hay tareas publicadas para esta materia.</p>
                                                ) : (
                                                    tareas.filter(t => t.materia_id === selectedMateria.id).map(t => (
                                                        <div key={t.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                            <div>
                                                                <h4 style={{ margin: 0, color: "#fff" }}>{t.titulo}</h4>
                                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Límite: {t.fecha_limite}</span>
                                                            </div>
                                                            <button className="btn btn-secondary" onClick={() => handleLoadEntregas(t)} style={{ padding: "4px 8px", fontSize: "0.75rem" }}>
                                                                Ver Entregas
                                                            </button>
                                                        </div>
                                                    ))
                                                )}
                                            </div>

                                            {/* Listado de Entregas recibidas */}
                                            {selectedTareaForEntregas && (
                                                <div style={{ marginTop: "20px", paddingTop: "15px", borderTop: "1px solid rgba(255,255,255,0.05)" }}>
                                                    <h4>Entregas: {selectedTareaForEntregas.titulo}</h4>
                                                    <div style={{ display: "grid", gap: "12px", marginTop: "10px" }}>
                                                        {entregas.length === 0 ? (
                                                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem" }}>Sin entregas registradas todavía.</p>
                                                        ) : (
                                                            entregas.map(ent => (
                                                                <div key={ent.id} style={{ padding: "12px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                                                    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", marginBottom: "6px" }}>
                                                                        <span style={{ fontWeight: "bold", fontSize: "0.85rem", color: "#fff" }}>{ent.alumno_nombre || `Alumno #${ent.alumno_id}`}</span>
                                                                        {ent.archivo_id && (
                                                                            <a 
                                                                                href={`https://api-pruebas.mitecnica.ar/archivos/file/${ent.archivo_id}`} 
                                                                                target="_blank" 
                                                                                rel="noreferrer" 
                                                                                className="btn btn-secondary" 
                                                                                style={{ padding: "2px 6px", fontSize: "0.75rem", textDecoration: "none" }}
                                                                            >
                                                                                Descargar Trabajo
                                                                            </a>
                                                                        )}
                                                                    </div>
                                                                    <p style={{ fontSize: "0.8rem", margin: "2px 0 6px 0", color: "var(--text-muted)" }}>Entregado: {ent.fecha_entrega} | Comentario: {ent.comentario || "Sin comentario"}</p>
                                                                    
                                                                    {/* FORMULARIO DE CALIFICACIÓN DE LA ENTREGA */}
                                                                    <div style={{ display: "flex", gap: "8px", alignItems: "center", borderTop: "1px dashed rgba(255,255,255,0.05)", paddingTop: "8px" }}>
                                                                        <input 
                                                                            type="number" 
                                                                            className="profile-input" 
                                                                            style={{ width: "80px", padding: "4px" }} 
                                                                            placeholder="Nota..." 
                                                                            value={gradingScore[ent.id] || ""}
                                                                            onChange={e => setGradingScore({ ...gradingScore, [ent.id]: e.target.value })}
                                                                            min={1} 
                                                                            max={10} 
                                                                            step={0.1}
                                                                        />
                                                                        <input 
                                                                            type="text" 
                                                                            className="profile-input" 
                                                                            style={{ flex: 1, padding: "4px" }} 
                                                                            placeholder="Feedback..." 
                                                                            value={gradingFeedback[ent.id] || ""}
                                                                            onChange={e => setGradingFeedback({ ...gradingFeedback, [ent.id]: e.target.value })}
                                                                        />
                                                                        <button 
                                                                            onClick={() => handleGradeSubmission(ent.id)} 
                                                                            className="profile-btn-primary" 
                                                                            style={{ padding: "4px 8px", width: "auto", fontSize: "0.8rem" }}
                                                                        >
                                                                            Calificar
                                                                        </button>
                                                                    </div>
                                                                </div>
                                                            ))
                                                        )}
                                                    </div>
                                                </div>
                                            )}
                                        </div>
                                    </div>
                                )}

                                {/* TAB LA CLASE: MATERIALES */}
                                {classroomTab === "materiales" && (
                                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                                        {/* Crear Material */}
                                        <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <h4>➕ Publicar Guía / Material</h4>
                                            <form onSubmit={handleCreateMaterial} style={{ marginTop: "15px" }}>
                                                <div style={{ marginBottom: "12px" }}>
                                                    <label style={{ display: "block", marginBottom: "4px" }}>Título</label>
                                                    <input type="text" className="profile-input" value={newMaterialTitle} onChange={e => setNewMaterialTitle(e.target.value)} required />
                                                </div>
                                                <div style={{ marginBottom: "20px" }}>
                                                    <label style={{ display: "block", marginBottom: "4px" }}>Descripción / Link del Apunte</label>
                                                    <textarea className="profile-input" style={{ height: "80px", resize: "none" }} value={newMaterialDesc} onChange={e => setNewMaterialDesc(e.target.value)} required></textarea>
                                                </div>
                                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Publicar Guía</button>
                                            </form>
                                        </div>

                                        {/* Listado de Materiales */}
                                        <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <h4>Guías y Apuntes Activos</h4>
                                            <div style={{ marginTop: "15px", display: "grid", gap: "10px" }}>
                                                {materiales.filter(mat => mat.materia_id === selectedMateria.id).length === 0 ? (
                                                    <p style={{ color: "var(--text-muted)" }}>No hay material de estudio cargado.</p>
                                                ) : (
                                                    materiales.filter(mat => mat.materia_id === selectedMateria.id).map(mat => (
                                                        <div key={mat.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                                            <h4 style={{ margin: 0, color: "#fff" }}>📄 {mat.titulo}</h4>
                                                            <p style={{ margin: "5px 0 0 0", fontSize: "0.85rem", color: "var(--text-muted)" }}>{mat.descripcion}</p>
                                                        </div>
                                                    ))
                                                )}
                                            </div>
                                        </div>
                                    </div>
                                )}
                            </div>
                        )}
                    </div>
                )}

                {/* TAB 2: MI PERFIL (EN BODY) */}
                {activeTab === "panol" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Formulario Pedir Herramienta */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>🔧 Solicitar Herramientas de Pañol</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Seleccione la herramienta de taller y asiente su pedido para retirarla.</p>
                            
                            <form onSubmit={handleRequestTool}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Seleccione Herramienta</label>
                                    <select className="profile-input" value={selectedToolId} onChange={e => setSelectedToolId(e.target.value)} required>
                                        <option value="">Seleccione una herramienta...</option>
                                        {tools.map(t => (
                                            <option key={t.id} value={t.id} disabled={t.stock <= 0}>
                                                {t.nombre} (Stock: {t.stock})
                                            </option>
                                        ))}
                                    </select>
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Cantidad</label>
                                    <input 
                                        type="number" 
                                        className="profile-input" 
                                        value={selectedToolQty} 
                                        onChange={e => setSelectedToolQty(e.target.value)} 
                                        min={1} 
                                        required 
                                    />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Solicitar Préstamo</button>
                            </form>
                        </div>

                        {/* Listado Mis Pedidos */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Mis Solicitudes de Herramientas</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px", maxHeight: "400px", overflowY: "auto" }}>
                                {myToolOrders.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>No has solicitado herramientas aún.</p>
                                ) : (
                                    myToolOrders.map(o => (
                                        <div key={o.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                <strong style={{ color: "#fff" }}>Pedido #{o.id}</strong>
                                                <span style={{ 
                                                    background: o.status === "entregado" || o.status === "prestado" ? "rgba(16,185,129,0.15)" : "rgba(243,156,18,0.15)", 
                                                    color: o.status === "entregado" || o.status === "prestado" ? "#10b981" : "#f39c12", 
                                                    padding: "4px 8px", 
                                                    borderRadius: "6px", 
                                                    fontSize: "0.75rem", 
                                                    fontWeight: "bold" 
                                                }}>
                                                    {o.status}
                                                </span>
                                            </div>
                                            <div style={{ marginTop: "8px", fontSize: "0.85rem", color: "var(--text-muted)" }}>
                                                {o.items.map(item => (
                                                    <div key={item.id}>• {item.tool_name} x{item.quantity}</div>
                                                ))}
                                            </div>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {activeTab === "perfil" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Editar Datos Personales */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>👤 Mis Datos de Docente</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Puedes completar o actualizar tus datos escolares aquí.</p>
                            
                            <form onSubmit={handleUpdateProfile}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre</label>
                                    <input type="text" className="profile-input" value={nombre} onChange={e => setNombre(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Apellido</label>
                                    <input type="text" className="profile-input" value={apellido} onChange={e => setApellido(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>DNI</label>
                                    <input type="text" className="profile-input" value={dni} onChange={e => setDni(e.target.value)} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                    {loading ? "Guardando..." : "Guardar Cambios"}
                                </button>
                            </form>
                        </div>

                        {/* Modificar Contraseña */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>🔑 Seguridad y Contraseña</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Cambia tu clave de acceso al campus virtual.</p>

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
