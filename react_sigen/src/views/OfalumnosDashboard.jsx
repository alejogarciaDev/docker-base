import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function OfalumnosDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("alumnos");
    
    // Core records states
    const [alumnos, setAlumnos] = useState([]);
    const [cursosList, setCursosList] = useState([]);
    const [searchQuery, setSearchQuery] = useState("");
    const [selectedCursoFilter, setSelectedCursoFilter] = useState("");
    const [selectedEstadoFilter, setSelectedEstadoFilter] = useState("Todos");
    const [sortBy, setSortBy] = useState("nombre");

    const [selectedAlumno, setSelectedAlumno] = useState(null);
    const [alumnoFiles, setAlumnoFiles] = useState([]);
    const [previewFile, setPreviewFile] = useState(null);

    // Forms: Inscribe/Create Student (Extended Fields)
    const [newNombre, setNewNombre] = useState("");
    const [newApellido, setNewApellido] = useState("");
    const [newDni, setNewDni] = useState("");
    const [newLegajo, setNewLegajo] = useState("");
    const [newFolio, setNewFolio] = useState("");
    const [newCurso, setNewCurso] = useState("");
    const [newTurno, setNewTurno] = useState("Mañana");
    const [newGrupoTaller, setNewGrupoTaller] = useState("");
    const [newEmail, setNewEmail] = useState("");
    const [newTelefono, setNewTelefono] = useState("");
    const [newDireccion, setNewDireccion] = useState("");
    const [newFechaNac, setNewFechaNac] = useState("");
    const [newEstado, setNewEstado] = useState("Activo");
    const [newObservaciones, setNewObservaciones] = useState("");

    // Forms: Edit Selected Student (Extended Fields)
    const [editNombre, setEditNombre] = useState("");
    const [editApellido, setEditApellido] = useState("");
    const [editDni, setEditDni] = useState("");
    const [editLegajo, setEditLegajo] = useState("");
    const [editFolio, setEditFolio] = useState("");
    const [editCurso, setEditCurso] = useState("");
    const [editTurno, setEditTurno] = useState("Mañana");
    const [editGrupoTaller, setEditGrupoTaller] = useState("");
    const [editEmail, setEditEmail] = useState("");
    const [editTelefono, setEditTelefono] = useState("");
    const [editDireccion, setEditDireccion] = useState("");
    const [editFechaNac, setEditFechaNac] = useState("");
    const [editEstado, setEditEstado] = useState("Activo");
    const [editObservaciones, setEditObservaciones] = useState("");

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
            
            try {
                const crs = await apiFetch("/cursos/");
                setCursosList(crs);
            } catch (e) {
                console.warn("No se pudieron cargar los cursos:", e);
            }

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
        setEditCurso(alumno.curso_nombre || alumno.curso || "");
        setEditTurno(alumno.turno || "Mañana");
        setEditGrupoTaller(alumno.grupo_taller || "");
        setEditEmail(alumno.email || alumno.correo_electronico || "");
        setEditTelefono(alumno.telefono || "");
        setEditDireccion(alumno.direccion || "");
        setEditFechaNac(alumno.fecha_nacimiento || "");
        setEditEstado(alumno.estado || "Activo");
        setEditObservaciones(alumno.observaciones || "");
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
                    folio: newFolio,
                    curso: newCurso,
                    turno: newTurno,
                    grupo_taller: newGrupoTaller,
                    email: newEmail,
                    telefono: newTelefono,
                    direccion: newDireccion,
                    fecha_nacimiento: newFechaNac,
                    estado: newEstado,
                    observaciones: newObservaciones
                })
            });
            setMsg({ text: "✓ Alumno registrado e inscrito con éxito.", type: "success" });
            setNewNombre("");
            setNewApellido("");
            setNewDni("");
            setNewLegajo("");
            setNewFolio("");
            setNewCurso("");
            setNewGrupoTaller("");
            setNewEmail("");
            setNewTelefono("");
            setNewDireccion("");
            setNewFechaNac("");
            setNewObservaciones("");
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
                    folio: editFolio,
                    curso: editCurso,
                    turno: editTurno,
                    grupo_taller: editGrupoTaller,
                    email: editEmail,
                    telefono: editTelefono,
                    direccion: editDireccion,
                    fecha_nacimiento: editFechaNac,
                    estado: editEstado,
                    observaciones: editObservaciones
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

    const handlePrintDocument = (fileUrl) => {
        const printWin = window.open(fileUrl, "_blank");
        if (printWin) {
            printWin.focus();
            setTimeout(() => {
                try {
                    printWin.print();
                } catch (_) {}
            }, 1000);
        }
    };

    const availableCursos = [...new Set([
        ...cursosList.map(c => c.nombre),
        ...alumnos.map(a => a.curso_nombre || a.curso).filter(Boolean)
    ])];

    const filteredAlumnos = alumnos.filter(a => {
        const searchStr = `${a.nombre || ""} ${a.apellido || ""} ${a.dni || ""} ${a.legajo || ""} ${a.email || ""} ${a.folio || ""}`.toLowerCase();
        const matchesSearch = searchStr.includes(searchQuery.toLowerCase());

        const cursoVal = a.curso_nombre || a.curso || "";
        const matchesCurso = !selectedCursoFilter || cursoVal === selectedCursoFilter;

        const estadoVal = a.estado || "Activo";
        const matchesEstado = selectedEstadoFilter === "Todos" || estadoVal.toLowerCase() === selectedEstadoFilter.toLowerCase();

        return matchesSearch && matchesCurso && matchesEstado;
    }).sort((a, b) => {
        if (sortBy === "dni") return (a.dni || "").localeCompare(b.dni || "");
        if (sortBy === "legajo") return (a.legajo || "").localeCompare(b.legajo || "");
        return (a.nombre || "").localeCompare(b.nombre || "");
    });

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Oficina de Alumnos" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "alumnos" ? "active" : ""} onClick={() => { setActiveTab("alumnos"); setSelectedAlumno(null); }}>
                        🎓 Matrícula / Alumnos ({alumnos.length})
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

                {/* TAB 1: MATRÍCULA / BUSCADOR Y FILTROS / EXPEDIENTE DE ALUMNO */}
                {activeTab === "alumnos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        
                        {/* VISTA 1.1: LISTADO CON FILTROS AVANZADOS TIPO MOBILE */}
                        {!selectedAlumno ? (
                            <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(360px, 1fr))", gap: "25px" }}>
                                
                                {/* Buscador y Filtros Avanzados (Como en el Celular) */}
                                <div className="form-card" style={{ order: 1 }}>
                                    <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "15px" }}>
                                        <h3 style={{ margin: 0 }}>🔍 Buscador y Filtros de Matrícula</h3>
                                        <span style={{ fontSize: "0.85rem", color: "var(--accent-color)", fontWeight: "bold" }}>
                                            {filteredAlumnos.length} Alumnos
                                        </span>
                                    </div>

                                    {/* Campo de búsqueda principal */}
                                    <div style={{ marginBottom: "15px" }}>
                                        <input 
                                            type="text" 
                                            className="profile-input" 
                                            placeholder="🔎 Buscar por DNI, Nombre, Apellido, Legajo o Email..."
                                            value={searchQuery}
                                            onChange={e => setSearchQuery(e.target.value)}
                                            style={{ width: "100%", fontSize: "0.95rem" }}
                                        />
                                    </div>

                                    {/* Filtros Secundarios: Curso, Estado y Orden */}
                                    <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "10px", marginBottom: "15px" }}>
                                        <div>
                                            <label style={{ fontSize: "0.75rem", color: "var(--text-muted)", display: "block", marginBottom: "4px" }}>Curso</label>
                                            <select
                                                className="profile-input"
                                                value={selectedCursoFilter}
                                                onChange={e => setSelectedCursoFilter(e.target.value)}
                                                style={{ width: "100%", fontSize: "0.85rem" }}
                                            >
                                                <option value="">Todos los Cursos</option>
                                                {availableCursos.map(c => (
                                                    <option key={c} value={c}>{c}</option>
                                                ))}
                                            </select>
                                        </div>

                                        <div>
                                            <label style={{ fontSize: "0.75rem", color: "var(--text-muted)", display: "block", marginBottom: "4px" }}>Estado</label>
                                            <select
                                                className="profile-input"
                                                value={selectedEstadoFilter}
                                                onChange={e => setSelectedEstadoFilter(e.target.value)}
                                                style={{ width: "100%", fontSize: "0.85rem" }}
                                            >
                                                <option value="Todos">Todos los Estados</option>
                                                <option value="Activo">Activos / Regulares</option>
                                                <option value="Egresado">Egresados</option>
                                                <option value="Ingresante">Ingresantes</option>
                                                <option value="Inactivo">Inactivos</option>
                                            </select>
                                        </div>

                                        <div>
                                            <label style={{ fontSize: "0.75rem", color: "var(--text-muted)", display: "block", marginBottom: "4px" }}>Ordenar Por</label>
                                            <select
                                                className="profile-input"
                                                value={sortBy}
                                                onChange={e => setSortBy(e.target.value)}
                                                style={{ width: "100%", fontSize: "0.85rem" }}
                                            >
                                                <option value="nombre">Nombre A-Z</option>
                                                <option value="dni">DNI</option>
                                                <option value="legajo">Legajo</option>
                                            </select>
                                        </div>
                                    </div>
                                    
                                    {/* Lista de Alumnos */}
                                    <div style={{ maxHeight: "450px", overflowY: "auto", display: "grid", gap: "10px" }}>
                                        {filteredAlumnos.length === 0 ? (
                                            <div style={{ padding: "30px", textAlign: "center", color: "var(--text-muted)" }}>
                                                <p>No se encontraron alumnos coincidentes con los filtros aplicados.</p>
                                                {(searchQuery || selectedCursoFilter || selectedEstadoFilter !== "Todos") && (
                                                    <button 
                                                        className="btn btn-secondary"
                                                        onClick={() => { setSearchQuery(""); setSelectedCursoFilter(""); setSelectedEstadoFilter("Todos"); }}
                                                        style={{ marginTop: "10px", fontSize: "0.85rem" }}
                                                    >
                                                        Limpiar Filtros
                                                    </button>
                                                )}
                                            </div>
                                        ) : (
                                            filteredAlumnos.map(a => (
                                                <div 
                                                    key={a.id} 
                                                    onClick={() => handleSelectAlumno(a)}
                                                    style={{ 
                                                        padding: "14px 16px", 
                                                        background: "rgba(255,255,255,0.02)", 
                                                        border: "1px solid rgba(255,255,255,0.06)", 
                                                        borderRadius: "12px", 
                                                        display: "flex", 
                                                        justifyContent: "space-between", 
                                                        alignItems: "center", 
                                                        cursor: "pointer", 
                                                        transition: "all 0.2s ease" 
                                                    }}
                                                    className="folder-card"
                                                >
                                                    <div>
                                                        <h4 style={{ margin: 0, color: "#fff", fontSize: "1rem" }}>{a.nombre} {a.apellido}</h4>
                                                        <div style={{ fontSize: "0.8rem", color: "var(--text-muted)", marginTop: "4px", display: "flex", gap: "12px" }}>
                                                            <span>🪪 DNI: <strong>{a.dni || "N/A"}</strong></span>
                                                            <span>📁 Legajo: <strong>{a.legajo || "S/A"}</strong></span>
                                                            {a.curso_nombre && <span>🏫 Curso: <strong>{a.curso_nombre}</strong></span>}
                                                        </div>
                                                    </div>
                                                    <span style={{ fontSize: "0.85rem", color: "var(--accent-color)", fontWeight: "bold" }}>Ver Legajo ➔</span>
                                                </div>
                                            ))
                                        )}
                                    </div>
                                </div>

                                {/* Formulario Registrar Nuevo Alumno con Campos Expandidos */}
                                <div className="form-card" style={{ order: 2 }}>
                                    <h3>➕ Inscribir Nuevo Alumno</h3>
                                    <form onSubmit={handleCreateAlumno} style={{ marginTop: "15px" }}>
                                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "12px", marginBottom: "12px" }}>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Nombre</label>
                                                <input type="text" className="profile-input" value={newNombre} onChange={e => setNewNombre(e.target.value)} required />
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Apellido</label>
                                                <input type="text" className="profile-input" value={newApellido} onChange={e => setNewApellido(e.target.value)} required />
                                            </div>
                                        </div>

                                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>DNI</label>
                                                <input type="text" className="profile-input" value={newDni} onChange={e => setNewDni(e.target.value)} required />
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Legajo</label>
                                                <input type="text" className="profile-input" value={newLegajo} onChange={e => setNewLegajo(e.target.value)} />
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Folio</label>
                                                <input type="text" className="profile-input" value={newFolio} onChange={e => setNewFolio(e.target.value)} />
                                            </div>
                                        </div>

                                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Curso / Año</label>
                                                <select className="profile-input" value={newCurso} onChange={e => setNewCurso(e.target.value)}>
                                                    <option value="">Sin curso</option>
                                                    {availableCursos.map(c => <option key={c} value={c}>{c}</option>)}
                                                </select>
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Turno</label>
                                                <select className="profile-input" value={newTurno} onChange={e => setNewTurno(e.target.value)}>
                                                    <option value="Mañana">Mañana</option>
                                                    <option value="Tarde">Tarde</option>
                                                    <option value="Noche">Noche</option>
                                                </select>
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Grupo Taller</label>
                                                <input type="text" className="profile-input" placeholder="Ej: Grupo 1" value={newGrupoTaller} onChange={e => setNewGrupoTaller(e.target.value)} />
                                            </div>
                                        </div>

                                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "12px", marginBottom: "12px" }}>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Email Alumno/Tutor</label>
                                                <input type="email" className="profile-input" value={newEmail} onChange={e => setNewEmail(e.target.value)} />
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Teléfono Contacto</label>
                                                <input type="text" className="profile-input" value={newTelefono} onChange={e => setNewTelefono(e.target.value)} />
                                            </div>
                                        </div>

                                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "12px", marginBottom: "12px" }}>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Dirección / Domicilio</label>
                                                <input type="text" className="profile-input" value={newDireccion} onChange={e => setNewDireccion(e.target.value)} />
                                            </div>
                                            <div>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Fecha Nacimiento</label>
                                                <input type="date" className="profile-input" value={newFechaNac} onChange={e => setNewFechaNac(e.target.value)} />
                                            </div>
                                        </div>

                                        <div style={{ marginBottom: "16px" }}>
                                            <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Observaciones / Ficha Médica</label>
                                            <textarea className="profile-input" rows="2" placeholder="Antecedentes, alergias o notas de inscripción..." value={newObservaciones} onChange={e => setNewObservaciones(e.target.value)} style={{ width: "100%", resize: "vertical" }} />
                                        </div>

                                        <button type="submit" className="profile-btn-primary" style={{ width: "100%", padding: "12px" }} disabled={loading}>
                                            {loading ? "Registrando..." : "Registrar e Inscribir Alumno"}
                                        </button>
                                    </form>
                                </div>
                            </div>
                        ) : (
                            /* VISTA 1.2: EXPEDIENTE, EDICIÓN COMPLETA Y LEGAJO DOCUMENTAL CON IMPRESIÓN */
                            <div>
                                <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", borderBottom: "1px solid rgba(255,255,255,0.08)", paddingBottom: "15px", marginBottom: "20px" }}>
                                    <div>
                                        <h3 style={{ color: "#fff", margin: 0, fontSize: "1.3rem" }}>📁 Expediente: {selectedAlumno.nombre} {selectedAlumno.apellido}</h3>
                                        <span style={{ color: "var(--text-muted)", fontSize: "0.85rem" }}>DNI: {selectedAlumno.dni || "N/A"} | Legajo: {selectedAlumno.legajo || "Sin asignar"}</span>
                                    </div>
                                    <button className="btn btn-secondary" onClick={() => setSelectedAlumno(null)}>⬅ Volver al Buscador</button>
                                </div>

                                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(360px, 1fr))", gap: "25px" }}>
                                    
                                    {/* Editar Información Detallada del Alumno */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.06)", borderRadius: "14px" }}>
                                        <h4>✏️ Modificar Información Completa del Alumno</h4>
                                        <form onSubmit={handleUpdateAlumno} style={{ marginTop: "15px" }}>
                                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Nombre</label>
                                                    <input type="text" className="profile-input" value={editNombre} onChange={e => setEditNombre(e.target.value)} required />
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Apellido</label>
                                                    <input type="text" className="profile-input" value={editApellido} onChange={e => setEditApellido(e.target.value)} required />
                                                </div>
                                            </div>

                                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>DNI</label>
                                                    <input type="text" className="profile-input" value={editDni} onChange={e => setEditDni(e.target.value)} required />
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Legajo</label>
                                                    <input type="text" className="profile-input" value={editLegajo} onChange={e => setEditLegajo(e.target.value)} />
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Folio</label>
                                                    <input type="text" className="profile-input" value={editFolio} onChange={e => setEditFolio(e.target.value)} />
                                                </div>
                                            </div>

                                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Curso / Año</label>
                                                    <select className="profile-input" value={editCurso} onChange={e => setEditCurso(e.target.value)}>
                                                        <option value="">Sin curso</option>
                                                        {availableCursos.map(c => <option key={c} value={c}>{c}</option>)}
                                                    </select>
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Turno</label>
                                                    <select className="profile-input" value={editTurno} onChange={e => setEditTurno(e.target.value)}>
                                                        <option value="Mañana">Mañana</option>
                                                        <option value="Tarde">Tarde</option>
                                                        <option value="Noche">Noche</option>
                                                    </select>
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Estado</label>
                                                    <select className="profile-input" value={editEstado} onChange={e => setEditEstado(e.target.value)}>
                                                        <option value="Activo">Activo</option>
                                                        <option value="Egresado">Egresado</option>
                                                        <option value="Ingresante">Ingresante</option>
                                                        <option value="Inactivo">Inactivo</option>
                                                    </select>
                                                </div>
                                            </div>

                                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Email Alumno/Tutor</label>
                                                    <input type="email" className="profile-input" value={editEmail} onChange={e => setEditEmail(e.target.value)} />
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Teléfono Contacto</label>
                                                    <input type="text" className="profile-input" value={editTelefono} onChange={e => setEditTelefono(e.target.value)} />
                                                </div>
                                            </div>

                                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "10px", marginBottom: "12px" }}>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Dirección / Domicilio</label>
                                                    <input type="text" className="profile-input" value={editDireccion} onChange={e => setEditDireccion(e.target.value)} />
                                                </div>
                                                <div>
                                                    <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Fecha Nacimiento</label>
                                                    <input type="date" className="profile-input" value={editFechaNac} onChange={e => setEditFechaNac(e.target.value)} />
                                                </div>
                                            </div>

                                            <div style={{ marginBottom: "16px" }}>
                                                <label style={{ display: "block", marginBottom: "4px", fontSize: "0.85rem" }}>Observaciones / Ficha Médica</label>
                                                <textarea className="profile-input" rows="2" value={editObservaciones} onChange={e => setEditObservaciones(e.target.value)} style={{ width: "100%", resize: "vertical" }} />
                                            </div>

                                            <button type="submit" className="profile-btn-primary" style={{ width: "100%", padding: "12px" }} disabled={loading}>
                                                {loading ? "Guardando..." : "Guardar Cambios del Expediente"}
                                            </button>
                                        </form>
                                    </div>

                                    {/* Archivos y Legajo Digital con Visualización e Impresión Directa */}
                                    <div className="form-card" style={{ padding: "20px", background: "rgba(255,255,255,0.01)", border: "1px solid rgba(255,255,255,0.06)", borderRadius: "14px" }}>
                                        <h4>📁 Legajo Digital (Documentos cargados)</h4>
                                        <div style={{ margin: "15px 0", display: "grid", gap: "10px", maxHeight: "300px", overflowY: "auto" }}>
                                            {alumnoFiles.length === 0 ? (
                                                <p style={{ color: "var(--text-muted)", fontSize: "0.9rem" }}>No hay documentos cargados en el legajo del alumno.</p>
                                            ) : (
                                                alumnoFiles.map(file => {
                                                    const fileUrl = `https://api-pruebas.mitecnica.ar/archivos/file/${file.id}`;
                                                    return (
                                                        <div key={file.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.06)", borderRadius: "10px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                            <div>
                                                                <span style={{ fontSize: "0.85rem", color: "#fff", fontWeight: "bold", display: "block", wordBreak: "break-all" }}>📄 {file.nombre_archivo}</span>
                                                                <span style={{ fontSize: "0.75rem", color: "var(--text-muted)" }}>Subido: {new Date(file.fecha_subida).toLocaleDateString()}</span>
                                                            </div>
                                                            <div style={{ display: "flex", gap: "6px" }}>
                                                                <button 
                                                                    onClick={() => setPreviewFile({ ...file, url: fileUrl })} 
                                                                    className="btn btn-secondary" 
                                                                    style={{ padding: "6px 10px", fontSize: "0.75rem" }}
                                                                    title="Ver Archivo"
                                                                >
                                                                    👁️ Ver
                                                                </button>
                                                                <button 
                                                                    onClick={() => handlePrintDocument(fileUrl)} 
                                                                    className="btn btn-secondary" 
                                                                    style={{ padding: "6px 10px", fontSize: "0.75rem", background: "rgba(59, 130, 246, 0.2)", color: "#60a5fa" }}
                                                                    title="Imprimir Documento"
                                                                >
                                                                    🖨️ Imprimir
                                                                </button>
                                                                <a 
                                                                    href={fileUrl} 
                                                                    target="_blank" 
                                                                    rel="noreferrer" 
                                                                    download
                                                                    className="btn btn-secondary" 
                                                                    style={{ padding: "6px 10px", fontSize: "0.75rem", textDecoration: "none" }}
                                                                    title="Descargar Archivo"
                                                                >
                                                                    ⬇️
                                                                </a>
                                                            </div>
                                                        </div>
                                                    );
                                                })
                                            )}
                                        </div>

                                        <div style={{ borderTop: "1px solid rgba(255,255,255,0.06)", paddingTop: "15px", marginTop: "15px" }}>
                                            <h4>➕ Adjuntar Nuevo Documento al Legajo</h4>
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
                                                <button type="submit" className="profile-btn-primary" style={{ width: "100%", padding: "10px" }} disabled={loading}>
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

                {/* TAB 2: ARCHIVOS Y RESOLUCIONES GENERALES CON PREVISUALIZACIÓN E IMPRESIÓN */}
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
                                            <div style={{ display: "flex", gap: "6px" }}>
                                                <button 
                                                    onClick={() => setPreviewFile({ nombre_archivo: ar.titulo, url: ar.url })} 
                                                    className="btn btn-secondary" 
                                                    style={{ padding: "6px 10px", fontSize: "0.8rem" }}
                                                >
                                                    👁️ Ver
                                                </button>
                                                <button 
                                                    onClick={() => handlePrintDocument(ar.url)} 
                                                    className="btn btn-secondary" 
                                                    style={{ padding: "6px 10px", fontSize: "0.8rem", background: "rgba(59, 130, 246, 0.2)", color: "#60a5fa" }}
                                                >
                                                    🖨️ Imprimir
                                                </button>
                                            </div>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* MODAL DE VISUALIZACIÓN E IMPRESIÓN DE ARCHIVOS */}
                {previewFile && (
                    <div style={{ position: "fixed", top: 0, left: 0, right: 0, bottom: 0, background: "rgba(0,0,0,0.85)", zIndex: 2000, display: "flex", alignItems: "center", justifyContent: "center", padding: "20px" }}>
                        <div style={{ background: "#1e293b", borderRadius: "16px", border: "1px solid rgba(255,255,255,0.12)", width: "100%", maxWidth: "900px", height: "85vh", display: "flex", flexDirection: "column", overflow: "hidden", boxShadow: "0 20px 50px rgba(0,0,0,0.5)" }}>
                            <div style={{ padding: "16px 24px", borderBottom: "1px solid rgba(255,255,255,0.1)", display: "flex", justifyContent: "space-between", alignItems: "center", background: "#0f172a" }}>
                                <h3 style={{ margin: 0, color: "#fff", fontSize: "1.1rem" }}>📄 Vista Previa: {previewFile.nombre_archivo}</h3>
                                <div style={{ display: "flex", gap: "10px" }}>
                                    <button 
                                        className="profile-btn-primary" 
                                        onClick={() => handlePrintDocument(previewFile.url)}
                                        style={{ padding: "8px 16px", fontSize: "0.9rem", display: "flex", alignItems: "center", gap: "6px" }}
                                    >
                                        🖨️ Imprimir Documento
                                    </button>
                                    <a 
                                        href={previewFile.url} 
                                        target="_blank" 
                                        rel="noreferrer" 
                                        download 
                                        className="btn btn-secondary" 
                                        style={{ padding: "8px 16px", fontSize: "0.9rem", textDecoration: "none" }}
                                    >
                                        ⬇️ Descargar
                                    </a>
                                    <button className="btn btn-secondary" onClick={() => setPreviewFile(null)} style={{ padding: "8px 14px" }}>✖ Cerrar</button>
                                </div>
                            </div>
                            <div style={{ flexGrow: 1, background: "#090d16", display: "flex", alignItems: "center", justifyContent: "center", overflow: "auto", padding: "10px" }}>
                                {previewFile.url.match(/\.(jpg|jpeg|png|gif|webp)$/i) ? (
                                    <img src={previewFile.url} alt={previewFile.nombre_archivo} style={{ maxWidth: "100%", maxHeight: "100%", objectFit: "contain", borderRadius: "8px" }} />
                                ) : (
                                    <iframe src={previewFile.url} title={previewFile.nombre_archivo} style={{ width: "100%", height: "100%", border: "none", borderRadius: "8px" }} />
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
