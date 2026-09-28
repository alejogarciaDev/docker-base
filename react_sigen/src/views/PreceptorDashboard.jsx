import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function PreceptorDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("asistencia");
    const [cursos, setCursos] = useState([]);
    const [selectedCurso, setSelectedCurso] = useState("");
    const [alumnos, setAlumnos] = useState([]);
    const [attendanceStates, setAttendanceStates] = useState({});
    
    // Calendario states
    const [currentDate, setCurrentDate] = useState(new Date());
    const [absenceDays, setAbsenceDays] = useState([]);
    const [selectedDay, setSelectedDay] = useState(null);
    const [selectedDayStudents, setSelectedDayStudents] = useState([]);

    // School announcements state (comunicados)
    const [comunicados, setComunicados] = useState([]);
    const [newComunicadoText, setNewComunicadoText] = useState("");

    // Profile states
    const [nombre, setNombre] = useState("");
    const [apellido, setApellido] = useState("");
    const [dni, setDni] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");
    const [preceptorInfo, setPreceptorInfo] = useState(null);

    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadInitialData();
    }, []);

    useEffect(() => {
        if (selectedCurso) {
            loadAlumnosForCurso();
            loadCursoAttendanceCalendar();
        }
    }, [selectedCurso, currentDate]);

    const loadInitialData = async () => {
        try {
            const user = JSON.parse(localStorage.getItem("user") || "{}");
            setPreceptorInfo(user);

            // Rellenar datos perfil
            const nameParts = user.name ? user.name.split(" ") : ["", ""];
            setNombre(nameParts[0] || "");
            setApellido(nameParts.slice(1).join(" ") || "");
            setDni(user.dni || "");

            // Cargar cursos
            const data = await apiFetch("/cursos/");
            setCursos(data);
            if (data.length > 0) setSelectedCurso(data[0].nombre);

            // Cargar comunicados
            loadComunicados();
        } catch (e) {
            console.error(e);
        }
    };

    const loadComunicados = async () => {
        try {
            const coms = await apiFetch("/campus/comunicados");
            setComunicados(coms);
        } catch (e) {
            console.warn("No se pudieron cargar comunicados:", e);
        }
    };

    const loadAlumnosForCurso = async () => {
        try {
            const data = await apiFetch(`/alumnos/`);
            const filtered = data.filter(a => a.curso_nombre === selectedCurso || a.curso === selectedCurso);
            setAlumnos(filtered);
            
            // Inicializar estados
            const initial = {};
            filtered.forEach(a => { initial[a.id] = "Presente"; });
            setAttendanceStates(initial);
        } catch (e) {
            console.error(e);
        }
    };

    const loadCursoAttendanceCalendar = async () => {
        if (!selectedCurso) return;
        try {
            const data = await apiFetch(`/asistencias/curso/${selectedCurso}`);
            
            // Encontrar días con ausencias
            const days = [];
            data.forEach(a => {
                if (a.estado === "Ausente" || a.estado === "Justificado") {
                    const dateObj = new Date(a.fecha);
                    if (dateObj.getMonth() === currentDate.getMonth() && dateObj.getFullYear() === currentDate.getFullYear()) {
                        days.push(dateObj.getDate());
                    }
                }
            });
            setAbsenceDays([...new Set(days)]);
        } catch (e) {
            console.error(e);
        }
    };

    const syncPendingOfflineAttendance = async () => {
        try {
            const rawQueue = localStorage.getItem("pending_offline_attendance");
            if (!rawQueue) return;
            const queue = JSON.parse(rawQueue);
            if (!Array.isArray(queue) || queue.length === 0) return;

            let remaining = [];
            let synced = 0;

            for (const item of queue) {
                try {
                    await apiFetch("/asistencias/lote", {
                        method: "POST",
                        body: JSON.stringify(item.payload)
                    });
                    synced++;
                } catch (_) {
                    remaining.push(item);
                }
            }

            localStorage.setItem("pending_offline_attendance", JSON.stringify(remaining));
            if (synced > 0) {
                setMsg({ text: `✓ ¡Sincronizado! Se enviaron ${synced} registros de asistencia tomados offline.`, type: "success" });
            }
        } catch (e) {
            console.error("Error al sincronizar asistencia offline:", e);
        }
    };

    useEffect(() => {
        syncPendingOfflineAttendance();
        const handleOnline = () => syncPendingOfflineAttendance();
        window.addEventListener("online", handleOnline);
        return () => window.removeEventListener("online", handleOnline);
    }, []);

    const handleTakeAttendance = async (e) => {
        e.preventDefault();
        setMsg({ text: "Registrando asistencia...", type: "info" });
        const todayStr = new Date().toISOString().split("T")[0];
        const items = alumnos.map(a => ({
            alumno_id: a.id,
            estado: attendanceStates[a.id] || "Presente"
        }));
        const payload = {
            fecha: todayStr,
            turno: "Mañana",
            items: items
        };

        try {
            await apiFetch("/asistencias/lote", {
                method: "POST",
                body: JSON.stringify(payload)
            });
            setMsg({ text: "✓ Asistencias del día registradas con éxito.", type: "success" });
            loadCursoAttendanceCalendar();
        } catch (err) {
            // Guardar offline en localStorage
            const rawQueue = localStorage.getItem("pending_offline_attendance") || "[]";
            const queue = JSON.parse(rawQueue);
            queue.push({
                curso: selectedCurso,
                date: todayStr,
                payload: payload
            });
            localStorage.setItem("pending_offline_attendance", JSON.stringify(queue));
            setMsg({ text: "📱 Guardado OFFLINE. La asistencia se subirá automáticamente cuando el dispositivo recupere conexión a internet.", type: "info" });
        }
    };

    const handleJustify = async (alumnoId, fechaStr) => {
        setMsg({ text: "Justificando inasistencia...", type: "info" });
        try {
            await apiFetch("/asistencias/justificar", {
                method: "POST",
                body: JSON.stringify({
                    alumno_id: alumnoId,
                    fecha: fechaStr,
                    justificado: true,
                    motivo: "Justificado por Preceptoría Web"
                })
            });
            setMsg({ text: "✓ Inasistencia justificada con éxito.", type: "success" });
            loadCursoAttendanceCalendar();
            if (selectedDay) selectCalendarDay(selectedDay);
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const selectCalendarDay = async (day) => {
        setSelectedDay(day);
        const month = String(currentDate.getMonth() + 1).padStart(2, "0");
        const dayStr = String(day).padStart(2, "0");
        const year = currentDate.getFullYear();
        const dateStr = `${year}-${month}-${dayStr}`;

        try {
            const data = await apiFetch(`/asistencias/curso/${selectedCurso}`);
            const dayRecords = data.filter(a => a.fecha === dateStr);
            
            const studentsList = dayRecords.map(r => {
                const s = alumnos.find(a => a.id === r.alumno_id);
                return {
                    id: r.alumno_id,
                    nombre: s ? `${s.nombre} ${s.apellido}` : `Alumno #${r.alumno_id}`,
                    estado: r.estado,
                    fecha: r.fecha
                };
            });
            setSelectedDayStudents(studentsList);
        } catch (e) {
            console.error(e);
        }
    };

    const handleCreateComunicado = async (e) => {
        e.preventDefault();
        if (!newComunicadoText) return;
        setMsg({ text: "Publicando comunicado...", type: "info" });

        try {
            await apiFetch("/campus/comunicados", {
                method: "POST",
                body: JSON.stringify({
                    mensaje: newComunicadoText
                })
            });
            setMsg({ text: "✓ Comunicado general publicado con éxito.", type: "success" });
            setNewComunicadoText("");
            loadComunicados();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE PERFIL ---
    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        if (!preceptorInfo) return;
        setLoading(true);
        setMsg({ text: "Actualizando datos...", type: "info" });

        try {
            await apiFetch(`/users/${preceptorInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    name: `${nombre} ${apellido}`,
                    dni
                })
            });
            setMsg({ text: "✓ Perfil actualizado con éxito.", type: "success" });
            loadInitialData();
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

    const changeMonth = (offset) => {
        const next = new Date(currentDate.getFullYear(), currentDate.getMonth() + offset, 1);
        setCurrentDate(next);
        setSelectedDay(null);
        setSelectedDayStudents([]);
    };

    const renderCalendarDays = () => {
        const year = currentDate.getFullYear();
        const month = currentDate.getMonth();
        const firstDayIndex = new Date(year, month, 1).getDay();
        const totalDays = new Date(year, month + 1, 0).getDate();
        
        const days = [];
        const offset = firstDayIndex === 0 ? 6 : firstDayIndex - 1;
        for (let i = 0; i < offset; i++) {
            days.push(<div key={`empty-${i}`} className="calendar-day empty"></div>);
        }

        for (let d = 1; d <= totalDays; d++) {
            const hasAbsence = absenceDays.includes(d);
            const isSelected = selectedDay === d;
            days.push(
                <div 
                    key={`day-${d}`} 
                    className={`calendar-day ${isSelected ? "selected" : ""} ${hasAbsence ? "has-absence" : ""}`}
                    onClick={() => selectCalendarDay(d)}
                    style={{ position: "relative", cursor: "pointer" }}
                >
                    <span>{d}</span>
                    {hasAbsence && <span style={{ position: "absolute", bottom: "4px", left: "50%", transform: "translateX(-50%)", width: "6px", height: "6px", background: "#ef4444", borderRadius: "50%" }}></span>}
                </div>
            );
        }
        return days;
    };

    const monthsNames = ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"];

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Preceptoría" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} onProfileClick={() => setActiveTab("perfil")} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                
                {/* Selector de Cursos (Solo útil para tabs de asistencia/calendario) */}
                {(activeTab === "asistencia" || activeTab === "calendario") && (
                    <div className="info-card" style={{ padding: "20px", background: "var(--card-bg)", display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px" }}>
                        <div>
                            <h3 style={{ margin: 0 }}>Curso Seleccionado</h3>
                            <p style={{ margin: "4px 0 0 0", color: "var(--text-muted)", fontSize: "0.9rem" }}>Selecciona un curso para tomar asistencia o inspeccionar inasistencias.</p>
                        </div>
                        <select className="profile-input" style={{ width: "200px" }} value={selectedCurso} onChange={e => { setSelectedCurso(e.target.value); setSelectedDay(null); setSelectedDayStudents([]); }}>
                            {cursos.map(c => (
                                <option key={c.id} value={c.nombre}>{c.nombre}</option>
                            ))}
                        </select>
                    </div>
                )}

                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "asistencia" ? "active" : ""} onClick={() => setActiveTab("asistencia")}>
                        📝 Toma de Asistencia
                    </button>
                    <button className={activeTab === "calendario" ? "active" : ""} onClick={() => setActiveTab("calendario")}>
                        📅 Calendario de Inasistencias
                    </button>
                    <button className={activeTab === "comunicados" ? "active" : ""} onClick={() => setActiveTab("comunicados")}>
                        📢 Comunicados Escolares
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

                {/* TAB 1: ASISTENCIA */}
                {activeTab === "asistencia" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px" }}>
                            <h3>Asistencia Diaria - {selectedCurso}</h3>
                            <button onClick={handleTakeAttendance} className="profile-btn-primary" style={{ width: "auto", padding: "10px 24px" }}>Guardar Registro</button>
                        </div>
                        
                        <div style={{ display: "grid", gap: "12px" }}>
                            {alumnos.map(a => (
                                <div key={a.id} style={{ display: "flex", justifyContent: "space-between", alignItems: "center", padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                    <span style={{ fontWeight: "600" }}>{a.nombre} {a.apellido}</span>
                                    <select 
                                        className="profile-input" 
                                        style={{ width: "150px" }} 
                                        value={attendanceStates[a.id] || "Presente"}
                                        onChange={e => setAttendanceStates({ ...attendanceStates, [a.id]: e.target.value })}
                                    >
                                        <option value="Presente">Presente</option>
                                        <option value="Ausente">Ausente</option>
                                        <option value="Tarde">Tarde</option>
                                        <option value="Justificado">Justificado</option>
                                    </select>
                                </div>
                            ))}
                        </div>
                    </div>
                )}

                {/* TAB 2: CALENDARIO */}
                {activeTab === "calendario" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px" }}>
                                <button className="btn btn-secondary" onClick={() => changeMonth(-1)}>◀</button>
                                <h3 style={{ margin: 0 }}>{monthsNames[currentDate.getMonth()]} {currentDate.getFullYear()}</h3>
                                <button className="btn btn-secondary" onClick={() => changeMonth(1)}>▶</button>
                            </div>
                            
                            <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: "8px", textAlign: "center", fontWeight: "bold", fontSize: "0.85rem", color: "var(--text-muted)", marginBottom: "10px" }}>
                                <div>Lun</div><div>Mar</div><div>Mié</div><div>Jue</div><div>Vie</div><div>Sáb</div><div>Dom</div>
                            </div>
                            
                            <div style={{ display: "grid", gridTemplateColumns: "repeat(7, 1fr)", gap: "8px" }}>
                                {renderCalendarDays()}
                            </div>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Inasistencias {selectedDay ? `días ${selectedDay}` : "del día"}</h3>
                            <div style={{ marginTop: "15px" }}>
                                {!selectedDay ? (
                                    <p>Selecciona un día en el calendario para auditar inasistencias o justificativos.</p>
                                ) : selectedDayStudents.length === 0 ? (
                                    <p>No se registraron ausencias o justificados para este día.</p>
                                ) : (
                                    selectedDayStudents.map(s => (
                                        <div key={s.id} style={{ padding: "12px", borderBottom: "1px solid rgba(255,255,255,0.05)", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0 }}>{s.nombre}</h4>
                                                <span style={{ fontSize: "0.8rem", color: s.estado === "Justificado" ? "#10b981" : "#ef4444", fontWeight: "bold" }}>
                                                    {s.estado}
                                                </span>
                                            </div>
                                            {s.estado === "Ausente" && (
                                                <button onClick={() => handleJustify(s.id, s.fecha)} className="btn btn-secondary" style={{ padding: "6px 12px", fontSize: "0.8rem", background: "rgba(16,185,129,0.1)", border: "1px solid rgba(16,185,129,0.2)", color: "#10b981" }}>
                                                    Justificar
                                                </button>
                                            )}
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 3: COMUNICADOS ESCOLARES */}
                {activeTab === "comunicados" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        {/* Publicar Comunicado */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>📢 Publicar Comunicado Escolar</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginBottom: "15px" }}>Publica avisos globales que verán alumnos y docentes en la cartelera de la app móvil y web.</p>
                            
                            <form onSubmit={handleCreateComunicado}>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Mensaje / Contenido del Boletín</label>
                                    <textarea 
                                        className="profile-input" 
                                        style={{ height: "120px", resize: "none" }} 
                                        placeholder="Escribe el cuerpo del comunicado aquí..."
                                        value={newComunicadoText}
                                        onChange={e => setNewComunicadoText(e.target.value)}
                                        required
                                    ></textarea>
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Publicar Comunicado</button>
                            </form>
                        </div>

                        {/* Listado de Comunicados */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Historial de Comunicados Activos</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px", maxHeight: "500px", overflowY: "auto" }}>
                                {comunicados.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>No hay comunicados cargados en la cartelera escolar.</p>
                                ) : (
                                    comunicados.map(c => (
                                        <div key={c.id} style={{ padding: "15px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <span style={{ fontSize: "0.75rem", color: "var(--accent-color)", display: "block" }}>Anuncio Global | ID #{c.id}</span>
                                            <p style={{ margin: "5px 0 0 0", color: "#fff", fontSize: "0.95rem" }}>{c.mensaje}</p>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 4: MI PERFIL */}
                {activeTab === "perfil" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Editar Datos Personales */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>👤 Mis Datos de Preceptor</h3>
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
