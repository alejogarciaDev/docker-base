import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function AlumnoDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("materias"); // Default to Classroom
    const [studentInfo, setStudentInfo] = useState(null);
    
    // Classroom states
    const [materias, setMaterias] = useState([]);
    const [selectedMateria, setSelectedMateria] = useState(null);
    const [materiaTab, setMateriaTab] = useState("tareas");
    const [tareas, setTareas] = useState([]);
    const [materiales, setMateriales] = useState([]);
    const [entregas, setEntregas] = useState([]);
    
    // Library states
    const [libros, setLibros] = useState([]);
    const [prestamos, setPrestamos] = useState([]);

    // Profile states
    const [nombre, setNombre] = useState("");
    const [apellido, setApellido] = useState("");
    const [dni, setDni] = useState("");
    const [folio, setFolio] = useState("");
    const [legajo, setLegajo] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");

    // Submission states (alumno entregando tarea)
    const [selectedFileForUpload, setSelectedFileForUpload] = useState({});
    const [commentForUpload, setCommentForUpload] = useState({});

    // Admin/Request states
    const [tramites, setTramites] = useState([]);
    const [newTramite, setNewTramite] = useState("");
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadData();
    }, []);

    const loadData = async () => {
        try {
            const user = JSON.parse(localStorage.getItem("user") || "{}");
            const alumnos = await apiFetch("/alumnos/");
            const student = alumnos.find(a => Number(a.user_id) === Number(user.id));
            setStudentInfo(student);

            if (student) {
                // Rellenar datos de perfil
                setNombre(student.nombre || "");
                setApellido(student.apellido || "");
                setDni(student.dni || "");
                setFolio(student.folio || "");
                setLegajo(student.legajo || "");

                // Cargar materias, tareas y materiales
                const allMaterias = await apiFetch("/materias/");
                const filteredMaterias = allMaterias.filter(m => Number(m.curso_id) === Number(student.curso_id) || m.curso === student.curso_nombre);
                setMaterias(filteredMaterias.length > 0 ? filteredMaterias : allMaterias);

                const t = await apiFetch("/campus/tareas");
                setTareas(t);
                const m = await apiFetch("/campus/materiales");
                setMateriales(m);

                // Cargar entregas del alumno
                const e = await apiFetch("/campus/mis-entregas");
                setEntregas(e);

                // Cargar libros y préstamos
                const lb = await apiFetch("/biblioteca/libros");
                setLibros(lb);
                try {
                    const pr = await apiFetch("/biblioteca/prestamos/mis-prestamos");
                    setPrestamos(pr);
                } catch (e) {
                    console.warn("No se pudieron cargar préstamos individuales:", e);
                }

                // Cargar trámites
                const tr = await apiFetch("/oficina/tramites");
                setTramites(tr.filter(x => x.alumno_id === student.id));
            }
        } catch (e) {
            console.error("Error cargando datos del alumno:", e);
        }
    };

    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        if (!studentInfo) return;
        setLoading(true);
        setMsg({ text: "Actualizando datos...", type: "info" });

        try {
            await apiFetch(`/alumnos/${studentInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    nombre,
                    apellido,
                    dni,
                    folio,
                    legajo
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

    const handleBorrowBook = async (libroId) => {
        const user = JSON.parse(localStorage.getItem("user") || "{}");
        setMsg({ text: "Procesando préstamo...", type: "info" });

        try {
            await apiFetch("/biblioteca/prestamos", {
                method: "POST",
                body: JSON.stringify({
                    libro_id: libroId,
                    user_id: user.id
                })
            });
            setMsg({ text: "✓ Solicitud de préstamo registrada. Retíralo en Biblioteca.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleRequestTramite = async (e) => {
        e.preventDefault();
        if (!newTramite || !studentInfo) return;

        setMsg({ text: "Solicitando trámite...", type: "info" });
        try {
            await apiFetch("/oficina/tramites", {
                method: "POST",
                body: JSON.stringify({
                    alumno_id: studentInfo.id,
                    tipo_tramite: newTramite,
                    observaciones: ""
                })
            });
            setMsg({ text: "✓ Trámite solicitado con éxito.", type: "success" });
            setNewTramite("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // FUNCIÓN PARA ENTREGAR TAREA (SUBIR ARCHIVO MULTIPART)
    const handleUploadHomework = async (tareaId) => {
        const file = selectedFileForUpload[tareaId];
        const comment = commentForUpload[tareaId] || "";
        if (!file) {
            setMsg({ text: "Por favor, seleccione un archivo para entregar la tarea.", type: "error" });
            return;
        }

        setLoading(true);
        setMsg({ text: "Subiendo entrega de tarea...", type: "info" });

        try {
            const formData = new FormData();
            formData.append("file", file);
            formData.append("comentario", comment);

            const token = localStorage.getItem("auth_token") || localStorage.getItem("token") || sessionStorage.getItem("auth_token") || sessionStorage.getItem("token");
            const res = await fetch(`https://api-pruebas.mitecnica.ar/campus/tareas/${tareaId}/entregar`, {
                method: "POST",
                headers: {
                    "Authorization": `Bearer ${token}`
                },
                body: formData
            });

            if (!res.ok) {
                const errData = await res.json().catch(() => ({ detail: "Error subiendo entrega" }));
                throw new Error(errData.detail || "Fallo en el servidor");
            }

            setMsg({ text: "✓ Tarea entregada con éxito. Ya puedes verla en tus entregas.", type: "success" });
            
            // Limpiar inputs
            setSelectedFileForUpload({ ...selectedFileForUpload, [tareaId]: null });
            setCommentForUpload({ ...commentForUpload, [tareaId]: "" });
            const fileInput = document.getElementById(`file_input_${tareaId}`);
            if (fileInput) fileInput.value = "";

            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Campus Alumno" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} onProfileClick={() => setActiveTab("perfil")} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                
                {/* Banner de Bienvenida */}
                <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)", marginBottom: "20px" }}>
                    {studentInfo ? (
                        <>
                            <h2>Bienvenido/a, {studentInfo.nombre} {studentInfo.apellido}</h2>
                            <p style={{ marginTop: "8px" }}>
                                <strong>Legajo:</strong> {studentInfo.legajo || 'Sin asignar'} | 
                                <strong> Folio:</strong> {studentInfo.folio || 'Sin asignar'} | 
                                <strong> DNI:</strong> {studentInfo.dni} | 
                                <strong style={{ color: "#f39c12" }}> Curso:</strong> {studentInfo.curso_nombre || "Sin curso asignado"}
                            </p>
                        </>
                    ) : (
                        <h2>Cargando campus virtual...</h2>
                    )}
                </div>

                {/* Tabs Principales en el Body */}
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "materias" ? "active" : ""} onClick={() => { setActiveTab("materias"); setSelectedMateria(null); }}>
                        📚 Mis Materias (Classroom)
                    </button>
                    <button className={activeTab === "biblioteca" ? "active" : ""} onClick={() => setActiveTab("biblioteca")}>
                        📖 Biblioteca Escolar
                    </button>
                    <button className={activeTab === "tramites" ? "active" : ""} onClick={() => setActiveTab("tramites")}>
                        📁 Trámites y Certificados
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

                {/* VISTA 1: CLASSROOM POR MATERIAS */}
                {activeTab === "materias" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        {!selectedMateria ? (
                            <>
                                <h3>Aula Virtual - Mis Materias</h3>
                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(250px, 1fr))", gap: "20px", marginTop: "20px" }}>
                                    {materias.map(m => (
                                        <div 
                                            key={m.id} 
                                            className="folder-card" 
                                            onClick={() => setSelectedMateria(m)}
                                            style={{ 
                                                background: "rgba(255,255,255,0.02)", 
                                                border: "1px solid rgba(255,255,255,0.05)", 
                                                borderRadius: "12px", 
                                                padding: "20px", 
                                                cursor: "pointer",
                                                transition: "all 0.3s ease" 
                                            }}
                                        >
                                            <span style={{ fontSize: "2.5rem" }}>📘</span>
                                            <h4 style={{ margin: "10px 0 5px 0", color: "#fff" }}>{m.nombre}</h4>
                                            <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Acceder al aula ➔</span>
                                        </div>
                                    ))}
                                </div>
                            </>
                        ) : (
                            // CLASSROOM INTERNO DE LA MATERIA SELECCIONADA
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <div>
                                        <h2 style={{ margin: 0, color: "#fff" }}>📘 {selectedMateria.nombre}</h2>
                                        <span style={{ color: "var(--text-muted)" }}>Aula Virtual y Materiales</span>
                                    </div>
                                    <button className="btn btn-secondary" onClick={() => setSelectedMateria(null)}>
                                        ⬅ Volver a Materias
                                    </button>
                                </div>

                                <div className="campus-tabs" style={{ marginBottom: "20px", background: "rgba(0,0,0,0.2)", padding: "5px", borderRadius: "8px" }}>
                                    <button className={materiaTab === "tareas" ? "active" : ""} onClick={() => setMateriaTab("tareas")}>
                                        📝 Tareas de la Materia
                                    </button>
                                    <button className={materiaTab === "materiales" ? "active" : ""} onClick={() => setMateriaTab("materiales")}>
                                        📖 Guías y Apuntes
                                    </button>
                                </div>

                                {materiaTab === "tareas" && (
                                    <div>
                                        {tareas.filter(t => t.materia_id === selectedMateria.id).length === 0 ? (
                                            <p style={{ color: "var(--text-muted)" }}>No hay tareas publicadas para esta materia.</p>
                                        ) : (
                                            tareas.filter(t => t.materia_id === selectedMateria.id).map(t => {
                                                const entregaObj = entregas.find(e => e.tarea_id === t.id);
                                                return (
                                                    <div key={t.id} style={{ padding: "18px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "10px", marginBottom: "15px" }}>
                                                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", marginBottom: "10px" }}>
                                                            <div>
                                                                <h4 style={{ margin: 0, color: "#fff" }}>{t.titulo}</h4>
                                                                <p style={{ margin: "5px 0 0 0", fontSize: "0.9rem", color: "var(--text-muted)" }}>{t.descripcion}</p>
                                                            </div>
                                                            <span style={{ fontSize: "0.85rem", color: "#f39c12", fontWeight: "bold" }}>Límite: {t.fecha_limite}</span>
                                                        </div>

                                                        {/* Estado de la entrega del alumno */}
                                                        {entregaObj ? (
                                                            <div style={{ background: "rgba(16,185,129,0.08)", border: "1px solid rgba(16,185,129,0.15)", borderRadius: "8px", padding: "12px", marginTop: "12px" }}>
                                                                <span style={{ color: "#10b981", fontWeight: "bold", fontSize: "0.85rem" }}>✓ Tarea Entregada</span>
                                                                <p style={{ margin: "4px 0 0 0", fontSize: "0.8rem", color: "var(--text-muted)" }}>Comentario: {entregaObj.comentario || "Sin comentario"}</p>
                                                                {entregaObj.calificacion ? (
                                                                    <div style={{ marginTop: "8px", paddingTop: "8px", borderTop: "1px solid rgba(16,185,129,0.1)" }}>
                                                                        <strong style={{ color: "var(--accent-gold)" }}>Nota: {entregaObj.calificacion.nota}</strong>
                                                                        <p style={{ margin: "2px 0 0 0", fontSize: "0.8rem", color: "var(--text-muted)" }}>Devolución: {entregaObj.calificacion.feedback}</p>
                                                                    </div>
                                                                ) : (
                                                                    <span style={{ fontSize: "0.8rem", color: "var(--text-muted)", display: "block", marginTop: "4px" }}>Esperando calificación del profesor...</span>
                                                                )}
                                                            </div>
                                                        ) : (
                                                            <div style={{ borderTop: "1px solid rgba(255,255,255,0.05)", paddingTop: "12px", marginTop: "12px" }}>
                                                                <span style={{ fontSize: "0.85rem", fontWeight: "600", color: "#fff", display: "block", marginBottom: "8px" }}>Entregar Trabajo Escrito</span>
                                                                <div style={{ display: "flex", gap: "10px", flexWrap: "wrap", alignItems: "center" }}>
                                                                    <input 
                                                                        type="file" 
                                                                        id={`file_input_${t.id}`}
                                                                        className="profile-input" 
                                                                        style={{ flex: 2, padding: "6px" }}
                                                                        onChange={e => setSelectedFileForUpload({ ...selectedFileForUpload, [t.id]: e.target.files[0] })}
                                                                    />
                                                                    <input 
                                                                        type="text" 
                                                                        className="profile-input" 
                                                                        style={{ flex: 2 }}
                                                                        placeholder="Comentario opcional..."
                                                                        value={commentForUpload[t.id] || ""}
                                                                        onChange={e => setCommentForUpload({ ...commentForUpload, [t.id]: e.target.value })}
                                                                    />
                                                                    <button 
                                                                        onClick={() => handleUploadHomework(t.id)} 
                                                                        className="profile-btn-primary" 
                                                                        style={{ flex: 1, minWidth: "120px" }}
                                                                        disabled={loading}
                                                                    >
                                                                        Subir Entrega
                                                                    </button>
                                                                </div>
                                                            </div>
                                                        )}
                                                    </div>
                                                );
                                            })
                                        )}
                                    </div>
                                )}

                                {materiaTab === "materiales" && (
                                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(280px, 1fr))", gap: "15px" }}>
                                        {materiales.filter(mat => mat.materia_id === selectedMateria.id).length === 0 ? (
                                            <p style={{ color: "var(--text-muted)" }}>No se han subido materiales de estudio.</p>
                                        ) : (
                                            materiales.filter(mat => mat.materia_id === selectedMateria.id).map(mat => (
                                                <div key={mat.id} style={{ background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", padding: "15px", borderRadius: "8px" }}>
                                                    <h4 style={{ margin: 0 }}>📄 {mat.titulo}</h4>
                                                    <p style={{ margin: "5px 0 0 0", fontSize: "0.85rem", color: "var(--text-muted)" }}>{mat.descripcion}</p>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                )}
                            </div>
                        )}
                    </div>
                )}

                {/* VISTA 2: BIBLIOTECA ESCOLAR */}
                {activeTab === "biblioteca" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Libros Disponibles</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px", maxHeight: "500px", overflowY: "auto" }}>
                                {libros.length === 0 ? (
                                    <p>Cargando catálogo...</p>
                                ) : (
                                    libros.map(l => {
                                        const isAvailable = (l.copias_disponibles !== undefined ? l.copias_disponibles : l.copias) > 0;
                                        return (
                                            <div key={l.id} style={{ padding: "15px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                <div>
                                                    <h4 style={{ margin: 0, color: "#fff" }}>{l.titulo}</h4>
                                                    <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>Autor: {l.autor} | Copias: {l.copias_disponibles !== undefined ? l.copias_disponibles : l.copias}</span>
                                                </div>
                                                <button 
                                                    onClick={() => handleBorrowBook(l.id)} 
                                                    className="btn btn-primary" 
                                                    disabled={!isAvailable}
                                                    style={{ padding: "6px 12px", fontSize: "0.8rem", background: isAvailable ? "var(--accent-color)" : "grey" }}
                                                >
                                                    {isAvailable ? "Pedir Prestado" : "Agotado"}
                                                </button>
                                            </div>
                                        );
                                    })
                                )}
                            </div>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Mis Préstamos Activos</h3>
                            <div style={{ marginTop: "15px" }}>
                                {prestamos.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>No tienes préstamos de libros solicitados en curso.</p>
                                ) : (
                                    prestamos.map(p => (
                                        <div key={p.id} style={{ padding: "12px", borderBottom: "1px solid rgba(255,255,255,0.05)", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0, fontSize: "0.95rem" }}>{p.libro_titulo || `Libro #${p.libro_id}`}</h4>
                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Préstamo ID: {p.id}</span>
                                            </div>
                                            <span style={{ background: "rgba(16,185,129,0.15)", color: "#10b981", padding: "4px 8px", borderRadius: "6px", fontSize: "0.8rem", fontWeight: "bold" }}>
                                                En Poseción
                                            </span>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* VISTA 3: TRÁMITES */}
                {activeTab === "tramites" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Solicitar Certificado</h3>
                            <form onSubmit={handleRequestTramite} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Tipo de Certificado</label>
                                    <select className="profile-input" value={newTramite} onChange={e => setNewTramite(e.target.value)} required>
                                        <option value="">Seleccione el trámite</option>
                                        <option value="Constancia de Alumno Regular">Constancia de Alumno Regular</option>
                                        <option value="Certificado Analítico Parcial">Certificado Analítico Parcial</option>
                                        <option value="Solicitud de Beca Interna">Solicitud de Beca Interna</option>
                                    </select>
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Solicitar Certificado</button>
                            </form>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Mis Trámites Solicitados</h3>
                            <div style={{ marginTop: "15px" }}>
                                {tramites.length === 0 ? (
                                    <p>Aún no has solicitado certificados.</p>
                                ) : (
                                    tramites.map(t => (
                                        <div key={t.id} style={{ padding: "12px", borderBottom: "1px solid rgba(255,255,255,0.05)", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0, fontSize: "0.95rem" }}>{t.tipo_tramite}</h4>
                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Solicitado: {t.fecha_solicitud}</span>
                                            </div>
                                            <span style={{ 
                                                background: t.estado === "Aprobado" ? "rgba(16,185,129,0.15)" : "rgba(243,156,12,0.15)", 
                                                color: t.estado === "Aprobado" ? "#10b981" : "#f39c12", 
                                                padding: "4px 8px", 
                                                borderRadius: "6px", 
                                                fontSize: "0.8rem", 
                                                fontWeight: "bold" 
                                            }}>
                                                {t.estado}
                                            </span>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* VISTA 4: MI PERFIL Y DATOS PERSONALES */}
                {activeTab === "perfil" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Editar Datos Personales */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>👤 Mis Datos Personales</h3>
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
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>DNI</label>
                                    <input type="text" className="profile-input" value={dni} onChange={e => setDni(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Folio</label>
                                    <input type="text" className="profile-input" value={folio} onChange={e => setFolio(e.target.value)} />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Legajo</label>
                                    <input type="text" className="profile-input" value={legajo} onChange={e => setLegajo(e.target.value)} />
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
