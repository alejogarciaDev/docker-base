import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function OfalumnosDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("alumnos");
    
    // Core records states
    const [alumnos, setAlumnos] = useState([]);
    const [searchQuery, setSearchQuery] = useState("");
    const [selectedCursoFilter, setSelectedCursoFilter] = useState("");
    const [selectedAlumno, setSelectedAlumno] = useState(null);
    const [alumnoFiles, setAlumnoFiles] = useState([]);

    // Forms: Inscribe/Create Student
    const [newNombre, setNewNombre] = useState("");
    const [newApellido, setNewApellido] = useState("");
    const [newDni, setNewDni] = useState("");
    const [newLegajo, setNewLegajo] = useState("");
    const [newFolio, setNewFolio] = useState("");

    // Forms: Edit Selected Student
    const [editNombre, setEditNombre] = useState("");
    const [editApellido, setEditApellido] = useState("");
    const [editDni, setEditDni] = useState("");
    const [editLegajo, setEditLegajo] = useState("");
    const [editFolio, setEditFolio] = useState("");

    // Forms: Upload File for Selected Student
    const [uploadFile, setUploadFile] = useState(null);

    // General files (Academic records) tab
    const [generalArchivos, setGeneralArchivos] = useState([]);
    const [generalFileTitle, setGeneralFileTitle] = useState("");
    const [generalFileDesc, setGeneralFileDesc] = useState("");
    const [generalUploadFile, setGeneralUploadFile] = useState(null);

    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadData();
    }, []);

    const loadData = async () => {
        try {
            const al = await apiFetch("/alumnos/");
            setAlumnos(al);
            
            // Cargar archivos generales (tab 2)
            try {
                const ar = await apiFetch("/oficina/archivos");
                setGeneralArchivos(ar);
            } catch (e) {
                console.warn("No se pudieron cargar archivos generales:", e);
            }
        } catch (e) {
            console.error("Error cargando oficina de alumnos:", e);
        }
    };

    const loadAlumnoFiles = async (alumnoId) => {
        try {
            const files = await apiFetch(`/archivos/alumno/${alumnoId}`);
            setAlumnoFiles(files);
        } catch (err) {
            console.warn("Error cargando archivos del alumno:", err);
            setAlumnoFiles([]);
        }
    };

    const handleSelectAlumno = (alumno) => {
        setSelectedAlumno(alumno);
        setEditNombre(alumno.nombre || "");
        setEditApellido(alumno.apellido || "");
        setEditDni(alumno.dni || "");
        setEditLegajo(alumno.legajo || "");
        setEditFolio(alumno.folio || "");
        loadAlumnoFiles(alumno.id);
    };

    const handleCreateAlumno = async (e) => {
        e.preventDefault();
        setLoading(true);
        setMsg({ text: "Registrando alumno...", type: "info" });
        try {
            await apiFetch("/alumnos/", {
                method: "POST",
                body: JSON.stringify({
                    nombre: newNombre,
                    apellido: newApellido,
                    dni: newDni,
                    legajo: newLegajo,
                    folio: newFolio
                })
            });
            setMsg({ text: "✓ Alumno registrado e inscrito con éxito.", type: "success" });
            setNewNombre("");
            setNewApellido("");
            setNewDni("");
            setNewLegajo("");
            setNewFolio("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const handleUpdateAlumno = async (e) => {
        e.preventDefault();
        if (!selectedAlumno) return;
        setLoading(true);
        setMsg({ text: "Actualizando expediente del alumno...", type: "info" });

        try {
            const updated = await apiFetch(`/alumnos/${selectedAlumno.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    nombre: editNombre,
                    apellido: editApellido,
                    dni: editDni,
                    legajo: editLegajo,
                    folio: editFolio
                })
            });
            setMsg({ text: "✓ Expediente del alumno actualizado con éxito.", type: "success" });
            setSelectedAlumno(updated);
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const handleUploadFileForAlumno = async (e) => {
        e.preventDefault();
        if (!uploadFile || !selectedAlumno) return;
        setLoading(true);
        setMsg({ text: "Subiendo archivo al legajo...", type: "info" });

        try {
            const formData = new FormData();
            formData.append("file", uploadFile);
            formData.append("alumno_id", selectedAlumno.id.toString());

            // Petición multipart/form-data
            const token = localStorage.getItem("auth_token") || localStorage.getItem("token") || sessionStorage.getItem("auth_token") || sessionStorage.getItem("token");
            const res = await fetch("https://api-pruebas.mitecnica.ar/archivos/upload", {
                method: "POST",
                headers: {
                    "Authorization": `Bearer ${token}`
                },
                body: formData
            });

            if (!res.ok) {
                const errData = await res.json().catch(() => ({ detail: "Error subiendo archivo" }));
                throw new Error(errData.detail || "Fallo en el servidor");
            }

            setMsg({ text: "✓ Archivo adjuntado al legajo del alumno con éxito.", type: "success" });
            setUploadFile(null);
            const fileInput = document.getElementById("alumnoFileInput");
            if (fileInput) fileInput.value = "";
            loadAlumnoFiles(selectedAlumno.id);
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const handleGeneralFileUpload = async (e) => {
        e.preventDefault();
        if (!generalUploadFile || !generalFileTitle) return;
        setLoading(true);
        setMsg({ text: "Subiendo documento general...", type: "info" });

        try {
            const formData = new FormData();
            formData.append("file", generalUploadFile);
            formData.append("titulo", generalFileTitle);
            formData.append("descripcion", generalFileDesc);

            await apiFetch("/oficina/archivos/upload", {
                method: "POST",
                body: formData
            });

            setMsg({ text: "✓ Documento general registrado.", type: "success" });
            setGeneralFileTitle("");
            setGeneralFileDesc("");
            setGeneralUploadFile(null);
            const fileInput = document.getElementById("generalFileInput");
            if (fileInput) fileInput.value = "";
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const availableCursos = [...new Set(alumnos.map(a => a.curso_nombre || a.curso).filter(Boolean))];

    const filteredAlumnos = alumnos.filter(a => {
        const full = `${a.nombre} ${a.apellido} ${a.dni} ${a.legajo || ""}`.toLowerCase();
        const matchesSearch = full.includes(searchQuery.toLowerCase());
        const cursoVal = a.curso_nombre || a.curso || "";
        const matchesCurso = !selectedCursoFilter || cursoVal === selectedCursoFilter;
        return matchesSearch && matchesCurso;
    });

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Oficina de Alumnos" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "alumnos" ? "active" : ""} onClick={() => { setActiveTab("alumnos"); setSelectedAlumno(null); }}>
                        🎓 Matrícula / Alumnos
                    </button>
                    <button className={activeTab === "archivos" ? "active" : ""} onClick={() => setActiveTab("archivos")}>
                        📄 Archivos y Resoluciones Generales
                    </button>
                </div>

                {msg.text && (
                    <div className={`alert alert-${msg.type}`} style={{ marginBottom: "20px" }}>
                        {msg.text}
                    </div>
                )}

                {/* TAB 1: MATRÍCULA / BUSCADOR / EXPEDIENTE DE ALUMNO */}
                {activeTab === "alumnos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        
                        {/* VISTA 1.1: LISTADO Y REGISTRO GENERAL */}
                        {!selectedAlumno ? (
                            <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "25px" }}>
                                {/* Formulario Registrar Alumno */}
                                <div className="form-card">
                                    <h3>Inscribir Nuevo Alumno</h3>
                                    <form onSubmit={handleCreateAlumno} style={{ marginTop: "15px" }}>
                                        <div style={{ marginBottom: "12px" }}>
                                            <label style={{ display: "block", marginBottom: "4px" }}>Nombre</label>
                                            <input type="text" className="profile-input" value={newNombre} onChange={e => setNewNombre(e.target.value)} required />
                                        </div>
                                        <div style={{ marginBottom: "12px" }}>
                                            <label style={{ display: "block", marginBottom: "4px" }}>Apellido</label>
                                            <input type="text" className="profile-input" value={newApellido} onChange={e => setNewApellido(e.target.value)} required />
                                        </div>
                                        <div style={{ marginBottom: "12px" }}>
                                            <label style={{ display: "block", marginBottom: "4px" }}>DNI</label>
                                            <input type="text" className="profile-input" value={newDni} onChange={e => setNewDni(e.target.value)} required />
                                        </div>
                                        <div style={{ marginBottom: "12px" }}>
                                            <label style={{ display: "block", marginBottom: "4px" }}>Legajo</label>
                                            <input type="text" className="profile-input" value={newLegajo} onChange={e => setNewLegajo(e.target.value)} />
                                        </div>
                                        <div style={{ marginBottom: "20px" }}>
                                            <label style={{ display: "block", marginBottom: "4px" }}>Folio</label>
                                            <input type="text" className="profile-input" value={newFolio} onChange={e => setNewFolio(e.target.value)} />
                                        </div>
                                        <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                            {loading ? "Registrando..." : "Registrar e Inscribir"}
                                        </button>
                                    </form>
                                </div>

                                {/* Buscador de Alumnos */}
                                <div className="form-card">
                                    <h3>Buscador y Ficheros Escolares</h3>
                                    <div style={{ display: "flex", gap: "10px", marginBottom: "20px" }}>
                                        <input 
                                            type="text" 
                                            className="profile-input" 
                                            placeholder="🔍 Buscar por DNI, nombre o legajo..."
                                            value={searchQuery}
                                            onChange={e => setSearchQuery(e.target.value)}
                                            style={{ flex: 2, marginBottom: 0 }}
                                        />
                                        <select
                                            className="profile-input"
                                            value={selectedCursoFilter}
                                            onChange={e => setSelectedCursoFilter(e.target.value)}
                                            style={{ flex: 1, minWidth: "140px" }}
                                        >
                                            <option value="">Todos los Cursos</option>
                                            {availableCursos.map(c => (
                                                <option key={c} value={c}>{c}</option>
                                            ))}
                                        </select>
                                    </div>
                                    
                                    <div style={{ maxHeight: "400px", overflowY: "auto", display: "grid", gap: "10px" }}>
                                        {filteredAlumnos.length === 0 ? (
                                            <p style={{ color: "var(--text-muted)", textAlign: "center" }}>No se encontraron alumnos.</p>
                                        ) : (
                                            filteredAlumnos.map(a => (
                                                <div 
                                                    key={a.id} 
                                                    onClick={() => handleSelectAlumno(a)}
                                                    style={{ padding: "15px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center", cursor: "pointer", transition: "all 0.2s" }}
                                                    className="folder-card"
                                                >
                                                    <div>
                                                        <h4 style={{ margin: 0, color: "#fff" }}>{a.nombre} {a.apellido}</h4>
                                                        <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>DNI: {a.dni} | Legajo: {a.legajo || "Sin asignar"}</span>
                                                    </div>
                                                    <span style={{ fontSize: "0.8rem", color: "var(--accent-color)" }}>Expediente ➔</span>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                </div>
                            </div>
                        ) : (
                            // VISTA 1.2: EXPEDIENTE Y EDICIÓN DEL ALUMNO SELECCIONADO
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.05)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <div>
                                        <h3 style={{ color: "#fff", margin: 0 }}>📁 Expediente: {selectedAlumno.nombre} {selectedAlumno.apellido}</h3>
                                        <span style={{ color: "var(--text-muted)", fontSize: "0.85rem" }}>Gestión de Matrícula y Legajo Documental</span>
                                    </div>
                                    <button className="btn btn-secondary" onClick={() => setSelectedAlumno(null)}>⬅ Volver al Buscador</button>
                                </div>

                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "25px" }}>
                                    {/* Editar Datos del Alumno */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                        <h4>✏️ Modificar Ficha del Alumno</h4>
                                        <form onSubmit={handleUpdateAlumno} style={{ marginTop: "15px" }}>
                                            <div style={{ marginBottom: "12px" }}>
                                                <label style={{ display: "block", marginBottom: "4px" }}>Nombre</label>
                                                <input type="text" className="profile-input" value={editNombre} onChange={e => setEditNombre(e.target.value)} required />
                                            </div>
                                            <div style={{ marginBottom: "12px" }}>
                                                <label style={{ display: "block", marginBottom: "4px" }}>Apellido</label>
                                                <input type="text" className="profile-input" value={editApellido} onChange={e => setEditApellido(e.target.value)} required />
                                            </div>
                                            <div style={{ marginBottom: "12px" }}>
                                                <label style={{ display: "block", marginBottom: "4px" }}>DNI</label>
                                                <input type="text" className="profile-input" value={editDni} onChange={e => setEditDni(e.target.value)} required />
                                            </div>
                                            <div style={{ marginBottom: "12px" }}>
                                                <label style={{ display: "block", marginBottom: "4px" }}>Legajo</label>
                                                <input type="text" className="profile-input" value={editLegajo} onChange={e => setEditLegajo(e.target.value)} />
                                            </div>
                                            <div style={{ marginBottom: "20px" }}>
                                                <label style={{ display: "block", marginBottom: "4px" }}>Folio</label>
                                                <input type="text" className="profile-input" value={editFolio} onChange={e => setEditFolio(e.target.value)} />
                                            </div>
                                            <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                                {loading ? "Guardando..." : "Guardar Cambios"}
                                            </button>
                                        </form>
                                    </div>

                                    {/* Archivos y Carga al Legajo del Alumno */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                        <h4>📁 Legajo Digital (Documentos cargados)</h4>
                                        <div style={{ margin: "15px 0", display: "grid", gap: "10px", maxHeight: "250px", overflowY: "auto" }}>
                                            {alumnoFiles.length === 0 ? (
                                                <p style={{ color: "var(--text-muted)", fontSize: "0.9rem" }}>No hay documentos cargados en el legajo del alumno.</p>
                                            ) : (
                                                alumnoFiles.map(file => (
                                                    <div key={file.id} style={{ padding: "10px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "6px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                        <div>
                                                            <span style={{ fontSize: "0.85rem", color: "#fff", display: "block", wordBreak: "break-all" }}>📄 {file.nombre_archivo}</span>
                                                            <span style={{ fontSize: "0.75rem", color: "var(--text-muted)" }}>Subido: {new Date(file.fecha_subida).toLocaleDateString()}</span>
                                                        </div>
                                                        <a 
                                                            href={`https://api-pruebas.mitecnica.ar/archivos/file/${file.id}`} 
                                                            target="_blank" 
                                                            rel="noreferrer" 
                                                            className="btn btn-secondary" 
                                                            style={{ padding: "4px 8px", fontSize: "0.75rem", textDecoration: "none" }}
                                                        >
                                                            Descargar
                                                        </a>
                                                    </div>
                                                ))
                                            )}
                                        </div>

                                        <div style={{ borderTop: "1px solid rgba(255,255,255,0.05)", paddingTop: "15px", marginTop: "15px" }}>
                                            <h4>➕ Cargar Documento al Legajo</h4>
                                            <form onSubmit={handleUploadFileForAlumno} style={{ marginTop: "10px" }}>
                                                <div style={{ marginBottom: "15px" }}>
                                                    <input 
                                                        type="file" 
                                                        id="alumnoFileInput"
                                                        className="profile-input" 
                                                        onChange={e => setUploadFile(e.target.files[0])} 
                                                        required 
                                                    />
                                                </div>
                                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                                    {loading ? "Subiendo..." : "Subir al Legajo"}
                                                </button>
                                            </form>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        )}
                    </div>
                )}

                {/* TAB 2: ARCHIVOS Y RESOLUCIONES GENERALES */}
                {activeTab === "archivos" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Subir Documentación Académica General</h3>
                            <form onSubmit={handleGeneralFileUpload} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Título del Documento</label>
                                    <input type="text" className="profile-input" value={generalFileTitle} onChange={e => setGeneralFileTitle(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Descripción / Detalle</label>
                                    <input type="text" className="profile-input" value={generalFileDesc} onChange={e => setGeneralFileDesc(e.target.value)} />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Seleccionar Archivo (PDF, DOCX, IMG)</label>
                                    <input type="file" id="generalFileInput" className="profile-input" onChange={e => setGeneralUploadFile(e.target.files[0])} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }} disabled={loading}>
                                    {loading ? "Subiendo..." : "Subir Archivo General"}
                                </button>
                            </form>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Archivos Generales Disponibles</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px" }}>
                                {generalArchivos.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>No hay archivos generales cargados.</p>
                                ) : (
                                    generalArchivos.map(ar => (
                                        <div key={ar.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0 }}>📄 {ar.titulo}</h4>
                                                <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>{ar.descripcion || "Sin descripción"}</span>
                                            </div>
                                            <a href={ar.url} target="_blank" rel="noreferrer" className="btn btn-secondary" style={{ padding: "6px 12px", fontSize: "0.8rem", textDecoration: "none" }}>
                                                Ver
                                            </a>
                                        </div>
                                    ))
                                )}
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
