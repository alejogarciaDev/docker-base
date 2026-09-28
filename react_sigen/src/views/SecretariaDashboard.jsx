import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function SecretariaDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [loading, setLoading] = useState(true);
    const [msg, setMsg] = useState({ text: "", type: "" });

    // Métricas y datos
    const [metricas, setMetricas] = useState({
        total_alumnos: 0,
        regulares: 0,
        inactivos: 0,
        egresados: 0,
        dados_de_baja: 0,
        cuentas_activas: 0,
        cuentas_sin_activar: 0,
        cuentas_bloqueadas: 0
    });
    const [alumnos, setAlumnos] = useState([]);
    const [auditLogs, setAuditLogs] = useState([]);

    // Filtros
    const [searchQuery, setSearchQuery] = useState("");
    const [cursoFilter, setCursoFilter] = useState("TODOS");
    const [turnoFilter, setTurnoFilter] = useState("TODOS");
    const [estadoAcadFilter, setEstadoAcadFilter] = useState("TODOS");
    const [estadoCuentaFilter, setEstadoCuentaFilter] = useState("TODOS");

    // Modales
    const [showCreateModal, setShowCreateModal] = useState(false);
    const [showFichaModal, setShowFichaModal] = useState(false);
    const [showAuditModal, setShowAuditModal] = useState(false);
    const [showResetPwdModal, setShowResetPwdModal] = useState(false);
    const [createdSuccessData, setCreatedSuccessData] = useState(null);

    // Alumno seleccionado
    const [selectedAlumno, setSelectedAlumno] = useState(null);
    const [alumnoFichaDetail, setAlumnoFichaDetail] = useState(null);

    // Formulario de Pre-registro
    const [newDni, setNewDni] = useState("");
    const [newNombre, setNewNombre] = useState("");
    const [newApellido, setNewApellido] = useState("");
    const [newFechaNac, setNewFechaNac] = useState("");
    const [newCurso, setNewCurso] = useState("1°");
    const [newDivision, setNewDivision] = useState("1°");
    const [newTurno, setNewTurno] = useState("Mañana");
    const [newEstadoAcad, setNewEstadoAcad] = useState("REGULAR");
    const [newTelefono, setNewTelefono] = useState("");
    const [newLegajo, setNewLegajo] = useState("");
    const [newFolio, setNewFolio] = useState("");
    const [newGrupoTaller, setNewGrupoTaller] = useState("");

    // Formulario de Reset Password
    const [resetPwdMode, setResetPwdMode] = useState("auto"); // "auto" o "manual"
    const [resetPwdCustom, setResetPwdCustom] = useState("");
    const [resetPwdMustChange, setResetPwdMustChange] = useState(true);
    const [resetPwdSuccessResult, setResetPwdSuccessResult] = useState(null);

    // Formulario de cambio de estado académico
    const [motivoCambioEstado, setMotivoCambioEstado] = useState("");

    useEffect(() => {
        loadData();
    }, []);

    const loadData = async () => {
        setLoading(true);
        try {
            const [m, al] = await Promise.all([
                apiFetch("/secretaria/metricas").catch(() => null),
                apiFetch("/secretaria/alumnos").catch(() => [])
            ]);
            if (m) setMetricas(m);
            if (Array.isArray(al)) setAlumnos(al);
        } catch (err) {
            setMsg({ text: "Error cargando datos de secretaría: " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const loadAuditoria = async () => {
        try {
            const logs = await apiFetch("/secretaria/auditoria?limit=100");
            if (Array.isArray(logs)) setAuditLogs(logs);
            setShowAuditModal(true);
        } catch (err) {
            alert("Error cargando auditoría: " + err.message);
        }
    };

    // Calcular contraseña temporal en tiempo real
    const previewTempPassword = () => {
        const dniClean = (newDni || "").replace(/\D/g, "");
        const last4 = dniClean.length >= 4 ? dniClean.slice(-4) : dniClean.padStart(4, "0");
        let datePart = "";
        const raw = (newFechaNac || "").trim();
        if (raw.includes("-") && raw.split("-")[0].length === 4) {
            const parts = raw.split("-");
            datePart = `${parts[2].padStart(2, "0")}${parts[1].padStart(2, "0")}${parts[0]}`;
        } else if (raw.includes("/")) {
            const parts = raw.split("/");
            if (parts[2] && parts[2].length === 4) {
                datePart = `${parts[0].padStart(2, "0")}${parts[1].padStart(2, "0")}${parts[2]}`;
            } else {
                datePart = raw.replace(/\D/g, "");
            }
        } else {
            datePart = raw.replace(/\D/g, "");
        }
        return `${datePart || "DDMMAAAA"}${last4 || "XXXX"}`;
    };

    // Pre-registro de alumno
    const handlePreRegistro = async (e) => {
        e.preventDefault();
        try {
            const payload = {
                dni: newDni.trim(),
                nombre: newNombre.trim(),
                apellido: newApellido.trim(),
                fecha_nacimiento: newFechaNac.trim(),
                curso: newCurso,
                division: newDivision,
                turno: newTurno,
                estado_academico: newEstadoAcad,
                telefono: newTelefono.trim() || null,
                legajo: newLegajo.trim() || null,
                folio: newFolio.trim() || null,
                grupo_taller: newGrupoTaller.trim() || null
            };

            const created = await apiFetch("/secretaria/alumnos", {
                method: "POST",
                body: JSON.stringify(payload)
            });

            setCreatedSuccessData(created);
            // Limpiar formulario
            setNewDni("");
            setNewNombre("");
            setNewApellido("");
            setNewFechaNac("");
            setNewTelefono("");
            setNewLegajo("");
            setNewFolio("");
            setNewGrupoTaller("");

            loadData();
        } catch (err) {
            alert("Error al pre-registrar alumno: " + err.message);
        }
    };

    // Abrir ficha detallada del alumno
    const openFicha = async (alumno) => {
        setSelectedAlumno(alumno);
        setShowFichaModal(true);
        setAlumnoFichaDetail(null);
        try {
            const detail = await apiFetch(`/secretaria/alumnos/${alumno.id}`);
            setAlumnoFichaDetail(detail);
        } catch (err) {
            console.error("Error cargando ficha:", err);
        }
    };

    // Actualizar Estado Académico
    const handleCambiarEstadoAcad = async (nuevoEstado) => {
        if (!selectedAlumno) return;
        if (!window.confirm(`¿Confirmás cambiar el estado académico a ${nuevoEstado}?`)) return;

        try {
            await apiFetch(`/secretaria/alumnos/${selectedAlumno.id}/estado-academico`, {
                method: "PUT",
                body: JSON.stringify({
                    estado_academico: nuevoEstado,
                    motivo: motivoCambioEstado || null
                })
            });
            setMotivoCambioEstado("");
            alert(`Estado académico actualizado a ${nuevoEstado}.`);
            // Refrescar ficha y tabla
            const detail = await apiFetch(`/secretaria/alumnos/${selectedAlumno.id}`);
            setAlumnoFichaDetail(detail);
            setSelectedAlumno(detail);
            loadData();
        } catch (err) {
            alert("Error actualizando estado académico: " + err.message);
        }
    };

    // Bloquear / Desbloquear Cuenta
    const handleToggleBloqueo = async () => {
        if (!selectedAlumno) return;
        const estaBloqueada = (alumnoFichaDetail?.estado_cuenta === "BLOQUEADA" || selectedAlumno.estado_cuenta === "BLOQUEADA");
        const accionTexto = estaBloqueada ? "desbloquear" : "bloquear";
        if (!window.confirm(`¿Confirmás ${accionTexto} la cuenta institucional de este alumno?`)) return;

        try {
            await apiFetch(`/secretaria/alumnos/${selectedAlumno.id}/bloqueo`, {
                method: "PUT",
                body: JSON.stringify({
                    bloqueada: !estaBloqueada,
                    motivo: "Acción desde dashboard de Secretaría"
                })
            });
            alert(`Cuenta ${estaBloqueada ? "desbloqueada" : "bloqueada"} exitosamente.`);
            const detail = await apiFetch(`/secretaria/alumnos/${selectedAlumno.id}`);
            setAlumnoFichaDetail(detail);
            setSelectedAlumno(detail);
            loadData();
        } catch (err) {
            alert("Error al cambiar estado de cuenta: " + err.message);
        }
    };

    // Reiniciar Contraseña
    const handleResetPassword = async (e) => {
        e.preventDefault();
        if (!selectedAlumno) return;

        try {
            const body = {
                new_password: resetPwdMode === "manual" ? resetPwdCustom.trim() : null,
                must_change_password: resetPwdMustChange
            };

            const res = await apiFetch(`/secretaria/alumnos/${selectedAlumno.id}/reset-password`, {
                method: "POST",
                body: JSON.stringify(body)
            });

            setResetPwdSuccessResult(res);
            loadData();
        } catch (err) {
            alert("Error al reiniciar contraseña: " + err.message);
        }
    };

    // Filtrado de alumnos
    const filteredAlumnos = alumnos.filter(a => {
        const q = searchQuery.toLowerCase().trim();
        const matchQuery = !q || (
            (a.dni && a.dni.toLowerCase().includes(q)) ||
            (a.nombre && a.nombre.toLowerCase().includes(q)) ||
            (a.apellido && a.apellido.toLowerCase().includes(q)) ||
            (a.legajo && a.legajo.toLowerCase().includes(q))
        );

        const matchCurso = cursoFilter === "TODOS" || a.curso === cursoFilter;
        const matchTurno = turnoFilter === "TODOS" || a.turno === turnoFilter;
        const matchEstadoAcad = estadoAcadFilter === "TODOS" || a.estado_academico === estadoAcadFilter;
        const matchEstadoCuenta = estadoCuentaFilter === "TODOS" || a.estado_cuenta === estadoCuentaFilter;

        return matchQuery && matchCurso && matchTurno && matchEstadoAcad && matchEstadoCuenta;
    });

    // Helper de badges
    const renderEstadoAcadBadge = (estado) => {
        switch (estado) {
            case "REGULAR":
                return <span style={{ background: "#10b981", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🟢 Regular</span>;
            case "EGRESADO":
                return <span style={{ background: "#3b82f6", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🔵 Egresado</span>;
            case "DADO_DE_BAJA":
                return <span style={{ background: "#ef4444", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🔴 Dado de Baja</span>;
            case "INACTIVO":
                return <span style={{ background: "#f59e0b", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🟡 Inactivo</span>;
            default:
                return <span style={{ background: "#6b7280", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem" }}>{estado || "Desconocido"}</span>;
        }
    };

    const renderEstadoCuentaBadge = (estado) => {
        switch (estado) {
            case "ACTIVA":
                return <span style={{ background: "#10b981", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🟢 Activa</span>;
            case "SIN_ACTIVAR":
                return <span style={{ background: "#64748b", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>⚪ Sin Activar</span>;
            case "ACTIVACION_PENDIENTE":
                return <span style={{ background: "#f59e0b", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>⏳ Pendiente</span>;
            case "BLOQUEADA":
                return <span style={{ background: "#dc2626", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem", fontWeight: "bold" }}>🔒 Bloqueada</span>;
            default:
                return <span style={{ background: "#6b7280", color: "#fff", padding: "4px 10px", borderRadius: "12px", fontSize: "0.8rem" }}>{estado || "Sin Activar"}</span>;
        }
    };

    return (
        <div className="layout-root">
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />

            <div className="layout-content">
                <Header 
                    title="🏛️ Panel de Secretaría — Mi Técnica" 
                    onMenuToggle={() => setSidebarOpen(!sidebarOpen)} 
                />

                <main className="main-container" style={{ padding: "24px", maxWidth: "1400px", margin: "0 auto" }}>
                    
                    {msg.text && (
                        <div style={{ padding: "12px 16px", borderRadius: "8px", marginBottom: "20px", background: msg.type === "error" ? "rgba(239, 68, 68, 0.2)" : "rgba(16, 185, 129, 0.2)", color: msg.type === "error" ? "#fca5a5" : "#6ee7b7", border: "1px solid" }}>
                            {msg.text}
                        </div>
                    )}

                    {/* Tarjetas KPI de Secretaría */}
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))", gap: "16px", marginBottom: "24px" }}>
                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(255,255,255,0.08)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#94a3b8" }}>Total Alumnos</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#fff", marginTop: "4px" }}>{metricas.total_alumnos}</div>
                        </div>

                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(16, 185, 129, 0.3)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#10b981", fontWeight: "bold" }}>🟢 Regulares</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#10b981", marginTop: "4px" }}>{metricas.regulares}</div>
                        </div>

                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(59, 130, 246, 0.3)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#3b82f6", fontWeight: "bold" }}>🔵 Egresados</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#3b82f6", marginTop: "4px" }}>{metricas.egresados}</div>
                        </div>

                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(239, 68, 68, 0.3)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#ef4444", fontWeight: "bold" }}>🔴 Dados de Baja</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#ef4444", marginTop: "4px" }}>{metricas.dados_de_baja}</div>
                        </div>

                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(148, 163, 184, 0.2)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#38bdf8" }}>🔐 Cuentas Activas</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#38bdf8", marginTop: "4px" }}>{metricas.cuentas_activas}</div>
                        </div>

                        <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(148, 163, 184, 0.2)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#94a3b8" }}>⚪ Sin Activar</div>
                            <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#cbd5e1", marginTop: "4px" }}>{metricas.cuentas_sin_activar}</div>
                        </div>

                        {metricas.cuentas_bloqueadas > 0 && (
                            <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "16px", borderRadius: "10px", border: "1px solid rgba(220, 38, 38, 0.4)" }}>
                                <div style={{ fontSize: "0.85rem", color: "#f87171", fontWeight: "bold" }}>🔒 Bloqueadas</div>
                                <div style={{ fontSize: "1.8rem", fontWeight: "bold", color: "#f87171", marginTop: "4px" }}>{metricas.cuentas_bloqueadas}</div>
                            </div>
                        )}
                    </div>

                    {/* Barra de Acciones y Búsqueda */}
                    <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "20px", borderRadius: "10px", marginBottom: "20px" }}>
                        <div style={{ display: "flex", flexWrap: "wrap", gap: "12px", alignItems: "center", justifyContent: "space-between" }}>
                            <div style={{ display: "flex", gap: "10px", flexWrap: "wrap", flex: 1, minWidth: "300px" }}>
                                <input
                                    type="text"
                                    placeholder="🔍 Buscar por DNI, Nombre, Apellido, Legajo..."
                                    value={searchQuery}
                                    onChange={(e) => setSearchQuery(e.target.value)}
                                    style={{ flex: 1, minWidth: "220px", padding: "10px 14px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                />

                                <select
                                    value={cursoFilter}
                                    onChange={(e) => setCursoFilter(e.target.value)}
                                    style={{ padding: "10px 14px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                >
                                    <option value="TODOS">Todos los Cursos</option>
                                    <option value="1°">1° Año</option>
                                    <option value="2°">2° Año</option>
                                    <option value="3°">3° Año</option>
                                    <option value="4°">4° Año</option>
                                    <option value="5°">5° Año</option>
                                    <option value="6°">6° Año</option>
                                    <option value="7°">7° Año</option>
                                </select>

                                <select
                                    value={turnoFilter}
                                    onChange={(e) => setTurnoFilter(e.target.value)}
                                    style={{ padding: "10px 14px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                >
                                    <option value="TODOS">Todos los Turnos</option>
                                    <option value="Mañana">Mañana</option>
                                    <option value="Tarde">Tarde</option>
                                    <option value="Vespertino">Vespertino</option>
                                    <option value="Doble">Doble</option>
                                </select>

                                <select
                                    value={estadoAcadFilter}
                                    onChange={(e) => setEstadoAcadFilter(e.target.value)}
                                    style={{ padding: "10px 14px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                >
                                    <option value="TODOS">Estado Académico (Todos)</option>
                                    <option value="REGULAR">🟢 Regular</option>
                                    <option value="INACTIVO">🟡 Inactivo</option>
                                    <option value="EGRESADO">🔵 Egresado</option>
                                    <option value="DADO_DE_BAJA">🔴 Dado de Baja</option>
                                </select>

                                <select
                                    value={estadoCuentaFilter}
                                    onChange={(e) => setEstadoCuentaFilter(e.target.value)}
                                    style={{ padding: "10px 14px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                >
                                    <option value="TODOS">Estado Cuenta (Todos)</option>
                                    <option value="ACTIVA">🟢 Activa</option>
                                    <option value="SIN_ACTIVAR">⚪ Sin Activar</option>
                                    <option value="BLOQUEADA">🔒 Bloqueada</option>
                                </select>
                            </div>

                            <div style={{ display: "flex", gap: "10px" }}>
                                <button
                                    onClick={() => { setCreatedSuccessData(null); setShowCreateModal(true); }}
                                    style={{ background: "#2563eb", color: "#fff", padding: "10px 18px", borderRadius: "6px", border: "none", cursor: "pointer", fontWeight: "bold" }}
                                >
                                    ➕ Nuevo Alumno
                                </button>

                                <button
                                    onClick={loadAuditoria}
                                    style={{ background: "#475569", color: "#fff", padding: "10px 16px", borderRadius: "6px", border: "none", cursor: "pointer" }}
                                >
                                    📜 Historial Auditoría
                                </button>
                            </div>
                        </div>
                    </div>

                    {/* Tabla de Alumnos de Secretaría */}
                    <div className="card" style={{ background: "var(--card-bg, #1e293b)", padding: "20px", borderRadius: "10px", overflowX: "auto" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "16px" }}>
                            <h3 style={{ margin: 0, color: "#fff", fontSize: "1.1rem" }}>
                                Listado de Alumnos ({filteredAlumnos.length})
                            </h3>
                            <button onClick={loadData} style={{ background: "none", border: "1px solid rgba(255,255,255,0.2)", color: "#94a3b8", padding: "6px 12px", borderRadius: "6px", cursor: "pointer" }}>
                                🔄 Actualizar
                            </button>
                        </div>

                        {loading ? (
                            <div style={{ textAlign: "center", padding: "40px", color: "#94a3b8" }}>Cargando registros...</div>
                        ) : filteredAlumnos.length === 0 ? (
                            <div style={{ textAlign: "center", padding: "40px", color: "#94a3b8" }}>
                                No se encontraron alumnos con los filtros seleccionados.
                            </div>
                        ) : (
                            <table style={{ width: "100%", borderCollapse: "collapse", color: "#e2e8f0", fontSize: "0.9rem" }}>
                                <thead>
                                    <tr style={{ borderBottom: "2px solid rgba(255,255,255,0.1)", textAlign: "left" }}>
                                        <th style={{ padding: "12px 10px" }}>DNI</th>
                                        <th style={{ padding: "12px 10px" }}>Alumno</th>
                                        <th style={{ padding: "12px 10px" }}>Curso / División</th>
                                        <th style={{ padding: "12px 10px" }}>Turno</th>
                                        <th style={{ padding: "12px 10px" }}>Estado Académico</th>
                                        <th style={{ padding: "12px 10px" }}>Estado Cuenta</th>
                                        <th style={{ padding: "12px 10px" }}>Identidad</th>
                                        <th style={{ padding: "12px 10px", textAlign: "right" }}>Acción</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    {filteredAlumnos.map((a) => (
                                        <tr 
                                            key={a.id} 
                                            style={{ borderBottom: "1px solid rgba(255,255,255,0.05)", cursor: "pointer", transition: "background 0.2s" }}
                                            onClick={() => openFicha(a)}
                                            onMouseEnter={(e) => e.currentTarget.style.background = "rgba(255,255,255,0.03)"}
                                            onMouseLeave={(e) => e.currentTarget.style.background = "transparent"}
                                        >
                                            <td style={{ padding: "12px 10px", fontWeight: "bold" }}>{a.dni}</td>
                                            <td style={{ padding: "12px 10px" }}>
                                                <div style={{ fontWeight: "600", color: "#fff" }}>{a.apellido}, {a.nombre}</div>
                                                {a.legajo && <div style={{ fontSize: "0.75rem", color: "#94a3b8" }}>Legajo: {a.legajo}</div>}
                                            </td>
                                            <td style={{ padding: "12px 10px" }}>{a.curso || "-"} {a.division || ""}</td>
                                            <td style={{ padding: "12px 10px" }}>{a.turno || "-"}</td>
                                            <td style={{ padding: "12px 10px" }}>{renderEstadoAcadBadge(a.estado_academico)}</td>
                                            <td style={{ padding: "12px 10px" }}>{renderEstadoCuentaBadge(a.estado_cuenta)}</td>
                                            <td style={{ padding: "12px 10px" }}>
                                                <span style={{ fontSize: "0.75rem", color: "#94a3b8" }}>⚪ No Verificada</span>
                                            </td>
                                            <td style={{ padding: "12px 10px", textAlign: "right" }}>
                                                <button
                                                    onClick={(e) => { e.stopPropagation(); openFicha(a); }}
                                                    style={{ background: "#334155", color: "#38bdf8", border: "1px solid #475569", padding: "6px 12px", borderRadius: "4px", cursor: "pointer", fontSize: "0.8rem" }}
                                                >
                                                    Ver Ficha
                                                </button>
                                            </td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        )}
                    </div>
                </main>
            </div>

            {/* MODAL: PRE-REGISTRO DE ALUMNO */}
            {showCreateModal && (
                <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,0.75)", display: "flex", alignItems: "center", justifyContent: "center", zIndex: 1200, padding: "20px" }}>
                    <div style={{ background: "#1e293b", borderRadius: "12px", width: "100%", maxWidth: "650px", maxHeight: "90vh", overflowY: "auto", padding: "24px", color: "#fff", border: "1px solid rgba(255,255,255,0.1)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "16px", borderBottom: "1px solid rgba(255,255,255,0.1)", paddingBottom: "12px" }}>
                            <h3 style={{ margin: 0, fontSize: "1.2rem", color: "#38bdf8" }}>➕ Pre-registro de Nuevo Alumno</h3>
                            <button onClick={() => setShowCreateModal(false)} style={{ background: "none", border: "none", color: "#94a3b8", fontSize: "1.2rem", cursor: "pointer" }}>✕</button>
                        </div>

                        {createdSuccessData ? (
                            <div style={{ textAlign: "center", padding: "20px" }}>
                                <div style={{ fontSize: "3rem", marginBottom: "10px" }}>🎉</div>
                                <h4 style={{ color: "#10b981", margin: "0 0 10px" }}>¡Alumno Pre-registrado con Éxito!</h4>
                                <p style={{ color: "#cbd5e1", fontSize: "0.95rem" }}>
                                    El registro institucional de <strong>{createdSuccessData.nombre} {createdSuccessData.apellido}</strong> (DNI: {createdSuccessData.dni}) fue creado.
                                </p>

                                <div style={{ background: "#0f172a", padding: "16px", borderRadius: "8px", border: "1px solid #38bdf8", margin: "20px 0", textAlign: "left" }}>
                                    <div style={{ fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>🔑 Contraseña temporal generada para el alumno:</div>
                                    <div style={{ fontSize: "1.4rem", fontWeight: "bold", color: "#38bdf8", letterSpacing: "1px" }}>{createdSuccessData.temp_password}</div>
                                    <div style={{ fontSize: "0.75rem", color: "#64748b", marginTop: "6px" }}>
                                        * Formato: Fecha de nacimiento (DDMMAAAA) + últimos 4 dígitos del DNI.
                                        <br />* El alumno deberá cambiarla obligatoriamente en su primer inicio de sesión.
                                    </div>
                                </div>

                                <div style={{ display: "flex", gap: "10px", justifyContent: "center" }}>
                                    <button
                                        onClick={() => {
                                            navigator.clipboard.writeText(`DNI: ${createdSuccessData.dni} | Contraseña temporal: ${createdSuccessData.temp_password}`);
                                            alert("Credenciales copiadas al portapapeles.");
                                        }}
                                        style={{ background: "#0284c7", color: "#fff", border: "none", padding: "10px 16px", borderRadius: "6px", cursor: "pointer", fontWeight: "bold" }}
                                    >
                                        📋 Copiar Credenciales
                                    </button>
                                    <button
                                        onClick={() => setCreatedSuccessData(null)}
                                        style={{ background: "#334155", color: "#fff", border: "none", padding: "10px 16px", borderRadius: "6px", cursor: "pointer" }}
                                    >
                                        Registrar Otro
                                    </button>
                                    <button
                                        onClick={() => setShowCreateModal(false)}
                                        style={{ background: "#10b981", color: "#fff", border: "none", padding: "10px 16px", borderRadius: "6px", cursor: "pointer", fontWeight: "bold" }}
                                    >
                                        Finalizar
                                    </button>
                                </div>
                            </div>
                        ) : (
                            <form onSubmit={handlePreRegistro}>
                                <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "14px" }}>
                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>DNI *</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="Ej: 45123456"
                                            value={newDni}
                                            onChange={(e) => setNewDni(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Fecha de Nacimiento *</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="DD/MM/AAAA (ej: 15/08/2010)"
                                            value={newFechaNac}
                                            onChange={(e) => setNewFechaNac(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Nombre *</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="Ej: Juan"
                                            value={newNombre}
                                            onChange={(e) => setNewNombre(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Apellido *</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="Ej: Pérez"
                                            value={newApellido}
                                            onChange={(e) => setNewApellido(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Curso *</label>
                                        <select
                                            value={newCurso}
                                            onChange={(e) => setNewCurso(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        >
                                            <option value="1°">1° Año</option>
                                            <option value="2°">2° Año</option>
                                            <option value="3°">3° Año</option>
                                            <option value="4°">4° Año</option>
                                            <option value="5°">5° Año</option>
                                            <option value="6°">6° Año</option>
                                            <option value="7°">7° Año</option>
                                        </select>
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>División *</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="Ej: 1°, 2°, A, B"
                                            value={newDivision}
                                            onChange={(e) => setNewDivision(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Turno *</label>
                                        <select
                                            value={newTurno}
                                            onChange={(e) => setNewTurno(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        >
                                            <option value="Mañana">Mañana</option>
                                            <option value="Tarde">Tarde</option>
                                            <option value="Vespertino">Vespertino</option>
                                            <option value="Doble">Doble</option>
                                        </select>
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Estado Académico Inicial</label>
                                        <select
                                            value={newEstadoAcad}
                                            onChange={(e) => setNewEstadoAcad(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        >
                                            <option value="REGULAR">🟢 REGULAR</option>
                                            <option value="INACTIVO">🟡 INACTIVO</option>
                                            <option value="EGRESADO">🔵 EGRESADO</option>
                                        </select>
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Teléfono de Contacto</label>
                                        <input
                                            type="text"
                                            placeholder="Ej: 11 2345-6789"
                                            value={newTelefono}
                                            onChange={(e) => setNewTelefono(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>

                                    <div>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Legajo (opcional)</label>
                                        <input
                                            type="text"
                                            placeholder="N° de legajo"
                                            value={newLegajo}
                                            onChange={(e) => setNewLegajo(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>
                                </div>

                                {/* Preview de clave temporal */}
                                <div style={{ background: "rgba(56, 189, 248, 0.08)", border: "1px dashed #38bdf8", padding: "12px", borderRadius: "6px", margin: "16px 0", fontSize: "0.85rem" }}>
                                    <span style={{ color: "#94a3b8" }}>Contraseña temporal que se asignará: </span>
                                    <strong style={{ color: "#38bdf8", fontFamily: "monospace" }}>{previewTempPassword()}</strong>
                                </div>

                                <div style={{ display: "flex", justifyContent: "flex-end", gap: "10px", marginTop: "16px" }}>
                                    <button
                                        type="button"
                                        onClick={() => setShowCreateModal(false)}
                                        style={{ background: "#475569", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer" }}
                                    >
                                        Cancelar
                                    </button>
                                    <button
                                        type="submit"
                                        style={{ background: "#2563eb", color: "#fff", border: "none", padding: "8px 20px", borderRadius: "6px", cursor: "pointer", fontWeight: "bold" }}
                                    >
                                        Pre-registrar Alumno
                                    </button>
                                </div>
                            </form>
                        )}
                    </div>
                </div>
            )}

            {/* MODAL: FICHA DEL ALUMNO */}
            {showFichaModal && selectedAlumno && (
                <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,0.75)", display: "flex", alignItems: "center", justifyContent: "center", zIndex: 1200, padding: "20px" }}>
                    <div style={{ background: "#1e293b", borderRadius: "12px", width: "100%", maxWidth: "750px", maxHeight: "90vh", overflowY: "auto", padding: "24px", color: "#fff", border: "1px solid rgba(255,255,255,0.1)" }}>
                        
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "flex-start", marginBottom: "16px", borderBottom: "1px solid rgba(255,255,255,0.1)", paddingBottom: "12px" }}>
                            <div>
                                <h3 style={{ margin: 0, fontSize: "1.3rem", color: "#fff" }}>
                                    {selectedAlumno.nombre} {selectedAlumno.apellido}
                                </h3>
                                <div style={{ fontSize: "0.9rem", color: "#94a3b8", marginTop: "2px" }}>
                                    DNI: <strong>{selectedAlumno.dni}</strong> | Legajo: <strong>{selectedAlumno.legajo || "S/L"}</strong>
                                </div>
                            </div>
                            <button onClick={() => setShowFichaModal(false)} style={{ background: "none", border: "none", color: "#94a3b8", fontSize: "1.2rem", cursor: "pointer" }}>✕</button>
                        </div>

                        {/* Bloque de Estados Independientes */}
                        <div style={{ background: "#0f172a", padding: "16px", borderRadius: "8px", marginBottom: "20px", border: "1px solid rgba(255,255,255,0.08)" }}>
                            <div style={{ fontSize: "0.85rem", color: "#94a3b8", fontWeight: "bold", marginBottom: "12px", textTransform: "uppercase", letterSpacing: "0.5px" }}>
                                Estados Independientes del Alumno
                            </div>

                            <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr 1fr", gap: "16px" }}>
                                <div>
                                    <div style={{ fontSize: "0.8rem", color: "#94a3b8" }}>1. Estado Académico</div>
                                    <div style={{ marginTop: "4px" }}>
                                        {renderEstadoAcadBadge(alumnoFichaDetail?.estado_academico || selectedAlumno.estado_academico)}
                                    </div>
                                </div>

                                <div>
                                    <div style={{ fontSize: "0.8rem", color: "#94a3b8" }}>2. Estado de Cuenta</div>
                                    <div style={{ marginTop: "4px" }}>
                                        {renderEstadoCuentaBadge(alumnoFichaDetail?.estado_cuenta || selectedAlumno.estado_cuenta)}
                                    </div>
                                </div>

                                <div>
                                    <div style={{ fontSize: "0.8rem", color: "#94a3b8" }}>3. Estado de Identidad</div>
                                    <div style={{ marginTop: "4px" }}>
                                        <span style={{ background: "#334155", color: "#cbd5e1", padding: "4px 8px", borderRadius: "10px", fontSize: "0.75rem" }}>
                                            ⚪ NO VERIFICADA
                                        </span>
                                    </div>
                                </div>
                            </div>
                        </div>

                        {/* Datos Académicos y Personales */}
                        <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: "20px", marginBottom: "20px" }}>
                            <div>
                                <h4 style={{ margin: "0 0 10px", fontSize: "0.95rem", color: "#38bdf8" }}>📚 Datos Académicos</h4>
                                <div style={{ fontSize: "0.85rem", lineHeight: "1.8", color: "#cbd5e1" }}>
                                    <div><strong>Curso:</strong> {selectedAlumno.curso || "No asignado"}</div>
                                    <div><strong>División:</strong> {selectedAlumno.division || "No asignada"}</div>
                                    <div><strong>Turno:</strong> {selectedAlumno.turno || "No asignado"}</div>
                                    <div><strong>Grupo Taller:</strong> {selectedAlumno.grupo_taller || "Ninguno"}</div>
                                </div>
                            </div>

                            <div>
                                <h4 style={{ margin: "0 0 10px", fontSize: "0.95rem", color: "#38bdf8" }}>👤 Datos Personales</h4>
                                <div style={{ fontSize: "0.85rem", lineHeight: "1.8", color: "#cbd5e1" }}>
                                    <div><strong>Fecha de Nacimiento:</strong> {selectedAlumno.fecha_nacimiento || "No informada"}</div>
                                    <div><strong>Teléfono:</strong> {selectedAlumno.telefono || "No informado"}</div>
                                    <div><strong>Folio:</strong> {selectedAlumno.folio || "S/F"}</div>
                                </div>
                            </div>
                        </div>

                        {/* Acciones de Gestión de Secretaría */}
                        <div style={{ borderTop: "1px solid rgba(255,255,255,0.1)", paddingTop: "16px", marginTop: "16px" }}>
                            <h4 style={{ margin: "0 0 12px", fontSize: "0.95rem", color: "#e2e8f0" }}>🛠️ Acciones Administrativas de Secretaría</h4>

                            <div style={{ display: "flex", flexWrap: "wrap", gap: "10px", marginBottom: "16px" }}>
                                <button
                                    onClick={() => handleCambiarEstadoAcad("REGULAR")}
                                    style={{ background: "#059669", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem", fontWeight: "bold" }}
                                >
                                    🟢 Marcar Regular
                                </button>
                                <button
                                    onClick={() => handleCambiarEstadoAcad("EGRESADO")}
                                    style={{ background: "#2563eb", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem", fontWeight: "bold" }}
                                >
                                    🔵 Registrar Egresado
                                </button>
                                <button
                                    onClick={() => handleCambiarEstadoAcad("INACTIVO")}
                                    style={{ background: "#d97706", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem" }}
                                >
                                    🟡 Marcar Inactivo
                                </button>
                                <button
                                    onClick={() => handleCambiarEstadoAcad("DADO_DE_BAJA")}
                                    style={{ background: "#dc2626", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem", fontWeight: "bold" }}
                                >
                                    🔴 Dar de Baja
                                </button>

                                <button
                                    onClick={handleToggleBloqueo}
                                    style={{ background: (alumnoFichaDetail?.estado_cuenta === "BLOQUEADA") ? "#16a34a" : "#b91c1c", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem", fontWeight: "bold" }}
                                >
                                    {(alumnoFichaDetail?.estado_cuenta === "BLOQUEADA") ? "🔓 Desbloquear Cuenta" : "🔒 Bloquear Cuenta"}
                                </button>

                                <button
                                    onClick={() => { setResetPwdSuccessResult(null); setShowResetPwdModal(true); }}
                                    style={{ background: "#4f46e5", color: "#fff", border: "none", padding: "8px 12px", borderRadius: "6px", cursor: "pointer", fontSize: "0.8rem", fontWeight: "bold" }}
                                >
                                    🔑 Reiniciar / Cambiar Contraseña
                                </button>
                            </div>
                        </div>

                        {/* Historial de Auditoría de este alumno */}
                        {alumnoFichaDetail?.auditoria && alumnoFichaDetail.auditoria.length > 0 && (
                            <div style={{ borderTop: "1px solid rgba(255,255,255,0.1)", paddingTop: "14px", marginTop: "14px" }}>
                                <h4 style={{ margin: "0 0 8px", fontSize: "0.85rem", color: "#94a3b8" }}>Bitácora de Modificaciones</h4>
                                <div style={{ maxHeight: "150px", overflowY: "auto", fontSize: "0.8rem" }}>
                                    {alumnoFichaDetail.auditoria.map((log) => (
                                        <div key={log.id} style={{ padding: "6px 0", borderBottom: "1px solid rgba(255,255,255,0.05)", display: "flex", justifyContent: "space-between" }}>
                                            <span>
                                                <strong style={{ color: "#38bdf8" }}>{log.action}</strong>: {log.details}
                                            </span>
                                            <span style={{ color: "#64748b" }}>
                                                {new Date(log.created_at).toLocaleString()} ({log.user_name || "Secretaría"})
                                            </span>
                                        </div>
                                    ))}
                                </div>
                            </div>
                        )}

                        <div style={{ display: "flex", justifyContent: "flex-end", marginTop: "20px" }}>
                            <button
                                onClick={() => setShowFichaModal(false)}
                                style={{ background: "#475569", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer" }}
                            >
                                Cerrar Ficha
                            </button>
                        </div>
                    </div>
                </div>
            )}

            {/* MODAL: REINICIAR / CAMBIAR CONTRASEÑA */}
            {showResetPwdModal && selectedAlumno && (
                <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,0.8)", display: "flex", alignItems: "center", justifyContent: "center", zIndex: 1300, padding: "20px" }}>
                    <div style={{ background: "#1e293b", borderRadius: "12px", width: "100%", maxWidth: "500px", padding: "24px", color: "#fff", border: "1px solid rgba(255,255,255,0.15)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "16px", borderBottom: "1px solid rgba(255,255,255,0.1)", paddingBottom: "10px" }}>
                            <h3 style={{ margin: 0, fontSize: "1.1rem", color: "#818cf8" }}>
                                🔑 Reiniciar Contraseña: {selectedAlumno.nombre} {selectedAlumno.apellido}
                            </h3>
                            <button onClick={() => setShowResetPwdModal(false)} style={{ background: "none", border: "none", color: "#94a3b8", fontSize: "1.2rem", cursor: "pointer" }}>✕</button>
                        </div>

                        {resetPwdSuccessResult ? (
                            <div style={{ textAlign: "center", padding: "16px" }}>
                                <div style={{ fontSize: "2.5rem", marginBottom: "8px" }}>✅</div>
                                <h4 style={{ color: "#10b981", margin: "0 0 8px" }}>¡Contraseña Actualizada!</h4>
                                <p style={{ fontSize: "0.9rem", color: "#cbd5e1" }}>
                                    Compartí esta contraseña con el alumno para su ingreso:
                                </p>

                                <div style={{ background: "#0f172a", padding: "14px", borderRadius: "8px", border: "1px solid #818cf8", margin: "16px 0", fontSize: "1.3rem", fontWeight: "bold", color: "#818cf8", letterSpacing: "1px" }}>
                                    {resetPwdSuccessResult.plain_password}
                                </div>

                                <div style={{ fontSize: "0.8rem", color: "#94a3b8", marginBottom: "20px" }}>
                                    {resetPwdSuccessResult.must_change_password ? "🔐 Se le exigirá cambiar la contraseña en su primer inicio." : "Cuenta habilitada de forma directa."}
                                </div>

                                <div style={{ display: "flex", gap: "10px", justifyContent: "center" }}>
                                    <button
                                        onClick={() => {
                                            navigator.clipboard.writeText(`DNI: ${selectedAlumno.dni} | Contraseña: ${resetPwdSuccessResult.plain_password}`);
                                            alert("Copiado al portapapeles.");
                                        }}
                                        style={{ background: "#4f46e5", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer", fontWeight: "bold" }}
                                    >
                                        📋 Copiar Credencial
                                    </button>
                                    <button
                                        onClick={() => setShowResetPwdModal(false)}
                                        style={{ background: "#334155", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer" }}
                                    >
                                        Listo
                                    </button>
                                </div>
                            </div>
                        ) : (
                            <form onSubmit={handleResetPassword}>
                                <div style={{ marginBottom: "16px" }}>
                                    <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "8px" }}>Método de reinicio:</label>
                                    <div style={{ display: "flex", gap: "12px" }}>
                                        <label style={{ display: "flex", alignItems: "center", gap: "6px", fontSize: "0.85rem", cursor: "pointer" }}>
                                            <input 
                                                type="radio" 
                                                name="pwdMode" 
                                                value="auto" 
                                                checked={resetPwdMode === "auto"} 
                                                onChange={() => setResetPwdMode("auto")} 
                                            />
                                            Contraseña Automática (Fecha + DNI)
                                        </label>
                                        <label style={{ display: "flex", alignItems: "center", gap: "6px", fontSize: "0.85rem", cursor: "pointer" }}>
                                            <input 
                                                type="radio" 
                                                name="pwdMode" 
                                                value="manual" 
                                                checked={resetPwdMode === "manual"} 
                                                onChange={() => setResetPwdMode("manual")} 
                                            />
                                            Personalizada
                                        </label>
                                    </div>
                                </div>

                                {resetPwdMode === "manual" && (
                                    <div style={{ marginBottom: "16px" }}>
                                        <label style={{ display: "block", fontSize: "0.85rem", color: "#94a3b8", marginBottom: "4px" }}>Nueva Contraseña:</label>
                                        <input
                                            type="text"
                                            required
                                            placeholder="Mínimo 6 caracteres"
                                            value={resetPwdCustom}
                                            onChange={(e) => setResetPwdCustom(e.target.value)}
                                            style={{ width: "100%", padding: "8px 12px", borderRadius: "6px", border: "1px solid rgba(255,255,255,0.2)", background: "#0f172a", color: "#fff" }}
                                        />
                                    </div>
                                )}

                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "flex", alignItems: "center", gap: "8px", fontSize: "0.85rem", cursor: "pointer", color: "#cbd5e1" }}>
                                        <input
                                            type="checkbox"
                                            checked={resetPwdMustChange}
                                            onChange={(e) => setResetPwdMustChange(e.target.checked)}
                                        />
                                        Exigir cambio obligatorio en el próximo inicio de sesión
                                    </label>
                                </div>

                                <div style={{ display: "flex", justifyContent: "flex-end", gap: "10px" }}>
                                    <button
                                        type="button"
                                        onClick={() => setShowResetPwdModal(false)}
                                        style={{ background: "#475569", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer" }}
                                    >
                                        Cancelar
                                    </button>
                                    <button
                                        type="submit"
                                        style={{ background: "#4f46e5", color: "#fff", border: "none", padding: "8px 18px", borderRadius: "6px", cursor: "pointer", fontWeight: "bold" }}
                                    >
                                        Aplicar Contraseña
                                    </button>
                                </div>
                            </form>
                        )}
                    </div>
                </div>
            )}

            {/* MODAL: HISTORIAL DE AUDITORÍA GENERAL */}
            {showAuditModal && (
                <div style={{ position: "fixed", inset: 0, background: "rgba(0,0,0,0.75)", display: "flex", alignItems: "center", justifyContent: "center", zIndex: 1200, padding: "20px" }}>
                    <div style={{ background: "#1e293b", borderRadius: "12px", width: "100%", maxWidth: "850px", maxHeight: "90vh", overflowY: "auto", padding: "24px", color: "#fff", border: "1px solid rgba(255,255,255,0.1)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "16px", borderBottom: "1px solid rgba(255,255,255,0.1)", paddingBottom: "12px" }}>
                            <h3 style={{ margin: 0, fontSize: "1.2rem", color: "#fff" }}>📜 Bitácora de Auditoría Administrativa</h3>
                            <button onClick={() => setShowAuditModal(false)} style={{ background: "none", border: "none", color: "#94a3b8", fontSize: "1.2rem", cursor: "pointer" }}>✕</button>
                        </div>

                        {auditLogs.length === 0 ? (
                            <div style={{ textAlign: "center", padding: "30px", color: "#94a3b8" }}>No hay registros de auditoría aún.</div>
                        ) : (
                            <table style={{ width: "100%", borderCollapse: "collapse", color: "#e2e8f0", fontSize: "0.85rem" }}>
                                <thead>
                                    <tr style={{ borderBottom: "2px solid rgba(255,255,255,0.1)", textAlign: "left" }}>
                                        <th style={{ padding: "10px" }}>Fecha / Hora</th>
                                        <th style={{ padding: "10px" }}>Operador Secretaría</th>
                                        <th style={{ padding: "10px" }}>Acción</th>
                                        <th style={{ padding: "10px" }}>Destinatario</th>
                                        <th style={{ padding: "10px" }}>Detalle</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    {auditLogs.map((log) => (
                                        <tr key={log.id} style={{ borderBottom: "1px solid rgba(255,255,255,0.05)" }}>
                                            <td style={{ padding: "10px", color: "#94a3b8" }}>{new Date(log.created_at).toLocaleString()}</td>
                                            <td style={{ padding: "10px" }}>{log.user_name || log.user_email || "Secretaría"}</td>
                                            <td style={{ padding: "10px", fontWeight: "bold", color: "#38bdf8" }}>{log.action}</td>
                                            <td style={{ padding: "10px" }}>{log.target_name || (log.target_dni ? `DNI ${log.target_dni}` : "-")}</td>
                                            <td style={{ padding: "10px", color: "#cbd5e1" }}>{log.details || "-"}</td>
                                        </tr>
                                    ))}
                                </tbody>
                            </table>
                        )}

                        <div style={{ display: "flex", justifyContent: "flex-end", marginTop: "20px" }}>
                            <button onClick={() => setShowAuditModal(false)} style={{ background: "#475569", color: "#fff", border: "none", padding: "8px 16px", borderRadius: "6px", cursor: "pointer" }}>
                                Cerrar
                            </button>
                        </div>
                    </div>
                </div>
            )}

        </div>
    );
}
