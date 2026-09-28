import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function PanolDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("pedidos");
    
    // Data list states
    const [categories, setCategories] = useState([]);
    const [tools, setTools] = useState([]);
    const [solicitudes, setSolicitudes] = useState([]);
    const [prestamosActivos, setPrestamosActivos] = useState([]);
    const [historialPrestamos, setHistorialPrestamos] = useState([]);

    // Search filters
    const [searchLoansQuery, setSearchLoansQuery] = useState("");
    const [searchToolsQuery, setSearchToolsQuery] = useState("");

    // Modal action states (Deliver / Return with Notes)
    const [selectedOrderForDeliver, setSelectedOrderForDeliver] = useState(null);
    const [deliverNotes, setDeliverNotes] = useState("");

    const [selectedLoanForReturn, setSelectedLoanForReturn] = useState(null);
    const [returnNotes, setReturnNotes] = useState("");
    
    // Forms states (Tool & Category creation)
    const [newCatName, setNewCatName] = useState("");
    const [newToolName, setNewToolName] = useState("");
    const [newToolBarcode, setNewToolBarcode] = useState("");
    const [newToolCat, setNewToolCat] = useState("");
    const [newToolStock, setNewToolStock] = useState(1);
    
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadAllData();
    }, []);

    const loadAllData = async () => {
        try {
            let cats = [];
            try {
                cats = await apiFetch("/categories/types");
            } catch (_) {}

            if (!cats || cats.length === 0) {
                try {
                    cats = await apiFetch("/categories/");
                } catch (_) {}
            }
            setCategories(cats || []);

            try {
                const tl = await apiFetch("/categories/tools");
                setTools(tl || []);
            } catch (_) {}

            try {
                const sol = await apiFetch("/orders/pending");
                setSolicitudes(sol || []);
            } catch (_) {}

            try {
                const pr = await apiFetch("/loans/active");
                setPrestamosActivos(pr || []);
            } catch (_) {}

            try {
                const hist = await apiFetch("/loans");
                setHistorialPrestamos(hist || []);
            } catch (_) {}
        } catch (e) {
            console.error("Error cargando pañol:", e);
        }
    };

    const handleCreateCategory = async (e) => {
        e.preventDefault();
        if (!newCatName) return;
        setMsg({ text: "Creando tipo/categoría...", type: "info" });
        try {
            await apiFetch("/categories/types/", {
                method: "POST",
                body: JSON.stringify({ name: newCatName, category_id: 1 })
            });
            setMsg({ text: "✓ Categoría/Tipo creado con éxito.", type: "success" });
            setNewCatName("");
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleCreateTool = async (e) => {
        e.preventDefault();
        if (!newToolName || !newToolCat) return;
        setMsg({ text: "Añadiendo herramienta...", type: "info" });
        try {
            await apiFetch("/categories/tools/", {
                method: "POST",
                body: JSON.stringify({
                    name: newToolName,
                    barcode: newToolBarcode || null,
                    type_id: parseInt(newToolCat),
                    stock: parseInt(newToolStock)
                })
            });
            setMsg({ text: "✓ Herramienta registrada con éxito.", type: "success" });
            setNewToolName("");
            setNewToolBarcode("");
            setNewToolCat("");
            setNewToolStock(1);
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // Confirm delivery of tool with optional notes
    const handleConfirmDeliveryWithNotes = async (e) => {
        e.preventDefault();
        if (!selectedOrderForDeliver) return;
        setLoading(true);
        setMsg({ text: "Procesando entrega de herramienta...", type: "info" });
        try {
            await apiFetch(`/orders/${selectedOrderForDeliver.id}/deliver`, {
                method: "POST",
                body: JSON.stringify({ notes: deliverNotes })
            });
            setMsg({ text: "✓ Herramienta entregada exitosamente al solicitante.", type: "success" });
            setSelectedOrderForDeliver(null);
            setDeliverNotes("");
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    // Confirm return of tool with optional notes
    const handleConfirmReturnWithNotes = async (e) => {
        e.preventDefault();
        if (!selectedLoanForReturn) return;
        setLoading(true);
        setMsg({ text: "Asentando devolución de herramienta...", type: "info" });
        try {
            await apiFetch(`/loans/${selectedLoanForReturn.id}/return`, {
                method: "POST",
                body: JSON.stringify({ description_return: returnNotes })
            });
            setMsg({ text: "✓ Devolución registrada exitosamente en el pañol.", type: "success" });
            setSelectedLoanForReturn(null);
            setReturnNotes("");
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    // Send return reminder notification
    const handleSendReminder = async (loanId) => {
        setMsg({ text: "Enviando recordatorio de devolución...", type: "info" });
        try {
            await apiFetch(`/loans/${loanId}/remind`, { method: "POST" });
            setMsg({ text: "🔔 Recordatorio enviado exitosamente al docente/alumno.", type: "success" });
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // Export audit history to CSV/Excel
    const handleExportExcel = () => {
        if (historialPrestamos.length === 0) {
            setMsg({ text: "No hay préstamos para exportar.", type: "error" });
            return;
        }

        const headers = ["ID Prestamo", "Herramienta", "Cantidad", "Solicitante", "Pañolero (Registro)", "Fecha Prestamo", "Fecha Devolucion", "Notas / Observaciones", "Estado"];
        
        const rows = historialPrestamos.map(p => [
            p.id,
            `"${(p.tool_name || "").replace(/"/g, '""')}"`,
            p.quantity,
            `"${(p.user_name || "").replace(/"/g, '""')}"`,
            `"${(p.panolero_name || "").replace(/"/g, '""')}"`,
            p.borrowed_at,
            p.returned_at || "Pendiente",
            `"${(p.description_return || p.notes || "").replace(/"/g, '""')}"`,
            p.status
        ]);

        const csvContent = [headers.join(","), ...rows.map(e => e.join(","))].join("\n");
        const blob = new Blob(["\ufeff" + csvContent], { type: "text/csv;charset=utf-8;" });
        const url = URL.createObjectURL(blob);
        const link = document.createElement("a");
        link.setAttribute("href", url);
        link.setAttribute("download", `historial_panol_${new Date().toISOString().slice(0,10)}.csv`);
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
        setMsg({ text: "✓ Historial exportado con éxito a Excel (CSV).", type: "success" });
    };

    const filteredPrestamosActivos = prestamosActivos.filter(p => {
        const str = `${p.herramienta_nombre || ""} ${p.user_name || ""} ${p.id}`.toLowerCase();
        return str.includes(searchLoansQuery.toLowerCase());
    });

    const filteredTools = tools.filter(t => {
        const str = `${t.name || ""} ${t.barcode || ""}`.toLowerCase();
        return str.includes(searchToolsQuery.toLowerCase());
    });

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Pañol y Herramientas" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "pedidos" ? "active" : ""} onClick={() => setActiveTab("pedidos")}>
                        📥 Gestión de Solicitudes ({solicitudes.length})
                    </button>
                    <button className={activeTab === "activos" ? "active" : ""} onClick={() => setActiveTab("activos")}>
                        🔄 Préstamos Activos ({prestamosActivos.length})
                    </button>
                    <button className={activeTab === "inventario" ? "active" : ""} onClick={() => setActiveTab("inventario")}>
                        🔧 Inventario de Herramientas ({tools.length})
                    </button>
                    <button className={activeTab === "auditoria" ? "active" : ""} onClick={() => setActiveTab("auditoria")}>
                        📊 Historial y Auditoría (Excel)
                    </button>
                </div>

                {msg.text && (
                    <div className={`alert alert-${msg.type}`} style={{ marginBottom: "20px" }}>
                        {msg.text}
                    </div>
                )}

                {/* TAB 1: SOLICITUDES Y PEDIDOS PENDIENTES */}
                {activeTab === "pedidos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px" }}>
                            <div>
                                <h3 style={{ margin: 0 }}>📥 Solicitudes Pendientes de Preparación y Entrega</h3>
                                <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginTop: "4px" }}>
                                    Entregue las herramientas solicitadas agregando notas o indicaciones al alumno o profesor.
                                </p>
                            </div>
                        </div>

                        <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(320px, 1fr))", gap: "16px" }}>
                            {solicitudes.length === 0 ? (
                                <p style={{ color: "var(--text-muted)", textAlign: "center", gridColumn: "1 / -1", padding: "30px" }}>
                                    No hay solicitudes de herramientas pendientes en este momento.
                                </p>
                            ) : (
                                solicitudes.map(s => (
                                    <div key={s.id} style={{ padding: "18px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.06)", borderRadius: "14px", display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                                        <div>
                                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "8px" }}>
                                                <h4 style={{ margin: 0, color: "#fff", fontSize: "1.05rem" }}>🔧 {s.herramienta_nombre || `Herramienta #${s.herramienta_id}`}</h4>
                                                <span style={{ background: "rgba(243,156,18,0.15)", color: "#f39c12", padding: "4px 8px", borderRadius: "6px", fontSize: "0.75rem", fontWeight: "bold" }}>
                                                    Pendiente
                                                </span>
                                            </div>
                                            <div style={{ fontSize: "0.85rem", color: "var(--text-muted)", marginBottom: "12px", display: "grid", gap: "4px" }}>
                                                <span>👤 Solicitante: <strong style={{ color: "#fff" }}>{s.user_name || `Usuario #${s.user_id}`}</strong></span>
                                                <span>🔢 Cantidad: <strong>{s.cantidad || 1}</strong></span>
                                                <span>📅 Solicitado: {s.created_at || "Hoy"}</span>
                                            </div>
                                        </div>

                                        <div style={{ display: "flex", gap: "10px", marginTop: "12px" }}>
                                            <button 
                                                onClick={() => { setSelectedOrderForDeliver(s); setDeliverNotes(""); }} 
                                                className="profile-btn-primary" 
                                                style={{ flex: 1, padding: "8px", fontSize: "0.85rem", display: "flex", alignItems: "center", justifyContent: "center", gap: "6px" }}
                                            >
                                                📤 Entregar con Nota
                                            </button>
                                        </div>
                                    </div>
                                ))
                            )}
                        </div>
                    </div>
                )}

                {/* TAB 2: PRÉSTAMOS ACTIVOS Y DEVOLUCIONES INTUITIVAS */}
                {activeTab === "activos" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px", flexWrap: "wrap", gap: "12px" }}>
                            <div>
                                <h3 style={{ margin: 0 }}>🔄 Préstamos Activos en Curso</h3>
                                <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginTop: "4px" }}>
                                    Busca por alumno o herramienta para asentar la devolución e ingresar observaciones sobre el estado.
                                </p>
                            </div>
                            <input 
                                type="text" 
                                className="profile-input" 
                                placeholder="🔎 Buscar por alumno, herramienta o ID..."
                                value={searchLoansQuery}
                                onChange={e => setSearchLoansQuery(e.target.value)}
                                style={{ width: "280px" }}
                            />
                        </div>

                        <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fill, minmax(340px, 1fr))", gap: "16px" }}>
                            {filteredPrestamosActivos.length === 0 ? (
                                <p style={{ color: "var(--text-muted)", textAlign: "center", gridColumn: "1 / -1", padding: "30px" }}>
                                    No hay préstamos activos coincidentes.
                                </p>
                            ) : (
                                filteredPrestamosActivos.map(p => (
                                    <div key={p.id} style={{ padding: "18px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.06)", borderRadius: "14px", display: "flex", flexDirection: "column", justifyContent: "space-between" }}>
                                        <div>
                                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "8px" }}>
                                                <h4 style={{ margin: 0, color: "#fff", fontSize: "1.05rem" }}>🔧 {p.herramienta_nombre || `Préstamo #${p.id}`}</h4>
                                                <span style={{ background: "rgba(59,130,246,0.15)", color: "#60a5fa", padding: "4px 8px", borderRadius: "6px", fontSize: "0.75rem", fontWeight: "bold" }}>
                                                    En Uso
                                                </span>
                                            </div>
                                            <div style={{ fontSize: "0.85rem", color: "var(--text-muted)", marginBottom: "12px", display: "grid", gap: "4px" }}>
                                                <span>👤 Retirado por: <strong style={{ color: "#fff" }}>{p.user_name}</strong></span>
                                                <span>🔢 Cantidad: <strong>{p.quantity || 1}</strong></span>
                                                <span>⏱️ Retirado el: {p.borrowed_at}</span>
                                                {p.notes && <span>📝 Nota de Entrega: <em>"{p.notes}"</em></span>}
                                            </div>
                                        </div>

                                        <div style={{ display: "flex", gap: "8px", marginTop: "12px" }}>
                                            <button 
                                                onClick={() => { setSelectedLoanForReturn(p); setReturnNotes(""); }} 
                                                className="profile-btn-primary" 
                                                style={{ flex: 2, padding: "8px", fontSize: "0.85rem", background: "#10b981", border: "none" }}
                                            >
                                                📥 Devolver con Nota
                                            </button>
                                            <button 
                                                onClick={() => handleSendReminder(p.id)} 
                                                className="btn btn-secondary" 
                                                style={{ flex: 1, padding: "8px", fontSize: "0.85rem" }}
                                                title="Enviar Recordatorio de Devolución"
                                            >
                                                🔔 Recordar
                                            </button>
                                        </div>
                                    </div>
                                ))
                            )}
                        </div>
                    </div>
                )}

                {/* TAB 3: INVENTARIO DE HERRAMIENTAS Y CATEGORÍAS */}
                {activeTab === "inventario" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>➕ Registrar Nueva Herramienta</h3>
                            <form onSubmit={handleCreateTool} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre de Herramienta</label>
                                    <input type="text" className="profile-input" value={newToolName} onChange={e => setNewToolName(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Categoría / Tipo de Herramienta</label>
                                    <select 
                                        className="profile-input" 
                                        value={newToolCat} 
                                        onChange={e => setNewToolCat(e.target.value)} 
                                        style={{ color: "#ffffff", background: "#1e293b" }}
                                        required
                                    >
                                        <option value="" style={{ color: "#aaaaaa", background: "#1e293b" }}>Seleccione categoría o tipo...</option>
                                        {categories.map(c => {
                                            const labelText = c.name || c.nombre || c.category_name || `Categoría #${c.id}`;
                                            const parentLabel = c.category_name ? ` (${c.category_name})` : '';
                                            return (
                                                <option key={c.id} value={c.id} style={{ color: "#ffffff", background: "#1e293b" }}>
                                                    {labelText}{parentLabel}
                                                </option>
                                            );
                                        })}
                                    </select>
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Stock Inicial</label>
                                    <input type="number" className="profile-input" value={newToolStock} onChange={e => setNewToolStock(e.target.value)} min={1} required />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Código de Barras / Serie (Opcional)</label>
                                    <input type="text" className="profile-input" value={newToolBarcode} onChange={e => setNewToolBarcode(e.target.value)} placeholder="Dejar en blanco si no usa código" />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%", padding: "12px" }}>Agregar Herramienta</button>
                            </form>

                            <div style={{ marginTop: "30px", paddingTop: "20px", borderTop: "1px solid rgba(255,255,255,0.06)" }}>
                                <h3>🏷️ Crear Nueva Categoría / Tipo</h3>
                                <form onSubmit={handleCreateCategory} style={{ marginTop: "12px" }}>
                                    <div style={{ marginBottom: "12px" }}>
                                        <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem" }}>Nombre del Tipo (ej: Martillo, Multímetro)</label>
                                        <input type="text" className="profile-input" value={newCatName} onChange={e => setNewCatName(e.target.value)} placeholder="Ej: Herramientas Eléctricas" required />
                                    </div>
                                    <button type="submit" className="btn btn-secondary" style={{ width: "100%", padding: "10px" }}>Registrar Categoría</button>
                                </form>
                            </div>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "15px" }}>
                                <h3 style={{ margin: 0 }}>🔧 Inventario de Herramientas</h3>
                                <input 
                                    type="text" 
                                    className="profile-input" 
                                    placeholder="🔎 Buscar..." 
                                    value={searchToolsQuery} 
                                    onChange={e => setSearchToolsQuery(e.target.value)} 
                                    style={{ width: "150px" }}
                                />
                            </div>

                            <div style={{ maxHeight: "450px", overflowY: "auto", display: "grid", gap: "10px" }}>
                                {filteredTools.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)", textAlign: "center", padding: "20px" }}>No hay herramientas cargadas en inventario.</p>
                                ) : (
                                    filteredTools.map(t => (
                                        <div key={t.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0, color: "#fff" }}>{t.name}</h4>
                                                <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Categoría: {t.type_name || t.category_name || "General"}</span>
                                            </div>
                                            <span style={{ background: t.stock > 0 ? "rgba(16,185,129,0.15)" : "rgba(239,68,68,0.15)", color: t.stock > 0 ? "#10b981" : "#ef4444", padding: "4px 10px", borderRadius: "20px", fontSize: "0.8rem", fontWeight: "bold" }}>
                                                Stock: {t.stock}
                                            </span>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 4: AUDITORÍA E HISTORIAL CON EXCEL */}
                {activeTab === "auditoria" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px", flexWrap: "wrap", gap: "10px" }}>
                            <div>
                                <h3 style={{ margin: 0 }}>Historial de Auditoría y Observaciones de Préstamos</h3>
                                <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginTop: "4px" }}>
                                    Inspeccione todos los registros de préstamos, entregas, notas de devolución y responsables.
                                </p>
                            </div>
                            <button onClick={handleExportExcel} className="profile-btn-primary" style={{ background: "#10b981", border: "none", display: "inline-flex", alignItems: "center", gap: "8px" }}>
                                📥 Exportar a Excel (CSV)
                            </button>
                        </div>

                        <div className="table-responsive" style={{ overflowX: "auto" }}>
                            <table style={{ width: "100%", borderCollapse: "collapse", color: "#fff" }}>
                                <thead>
                                    <tr style={{ textAlign: "left", borderBottom: "2px solid rgba(255,255,255,0.1)", background: "rgba(0,0,0,0.15)" }}>
                                        <th style={{ padding: "12px" }}>ID</th>
                                        <th style={{ padding: "12px" }}>Herramienta</th>
                                        <th style={{ padding: "12px" }}>Cantidad</th>
                                        <th style={{ padding: "12px" }}>Solicitante</th>
                                        <th style={{ padding: "12px" }}>Pañolero</th>
                                        <th style={{ padding: "12px" }}>Préstamo</th>
                                        <th style={{ padding: "12px" }}>Devolución</th>
                                        <th style={{ padding: "12px" }}>Notas / Observaciones</th>
                                        <th style={{ padding: "12px" }}>Estado</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    {historialPrestamos.length === 0 ? (
                                        <tr>
                                            <td colSpan="9" style={{ textAlign: "center", padding: "20px", color: "var(--text-muted)" }}>No hay registros de préstamos históricos.</td>
                                        </tr>
                                    ) : (
                                        historialPrestamos.map(p => (
                                            <tr key={p.id} style={{ borderBottom: "1px solid rgba(255,255,255,0.05)", background: p.status === "returned" ? "rgba(16,185,129,0.02)" : "rgba(243,156,18,0.02)" }}>
                                                <td style={{ padding: "12px" }}>{p.id}</td>
                                                <td style={{ padding: "12px", fontWeight: "bold" }}>{p.tool_name}</td>
                                                <td style={{ padding: "12px" }}>{p.quantity}</td>
                                                <td style={{ padding: "12px" }}>{p.user_name}</td>
                                                <td style={{ padding: "12px", color: "var(--accent-color)" }}>{p.panolero_name}</td>
                                                <td style={{ padding: "12px" }}>{p.borrowed_at}</td>
                                                <td style={{ padding: "12px" }}>{p.returned_at || "Pendiente"}</td>
                                                <td style={{ padding: "12px", fontStyle: "italic", fontSize: "0.85rem", color: "rgba(255,255,255,0.7)" }}>
                                                    {p.description_return || p.notes || "Sin observaciones"}
                                                </td>
                                                <td style={{ padding: "12px" }}>
                                                    <span style={{ 
                                                        background: p.status === "returned" ? "rgba(16,185,129,0.15)" : "rgba(243,156,18,0.15)", 
                                                        color: p.status === "returned" ? "#10b981" : "#f39c12", 
                                                        padding: "4px 8px", 
                                                        borderRadius: "6px", 
                                                        fontSize: "0.75rem", 
                                                        fontWeight: "bold" 
                                                    }}>
                                                        {p.status === "returned" ? "Devuelto" : "Pendiente"}
                                                    </span>
                                                </td>
                                            </tr>
                                        ))
                                    )}
                                </tbody>
                            </table>
                        </div>
                    </div>
                )}

                {/* MODAL 1: CONFIRMAR ENTREGA CON NOTA */}
                {selectedOrderForDeliver && (
                    <div style={{ position: "fixed", top: 0, left: 0, right: 0, bottom: 0, background: "rgba(0,0,0,0.85)", zIndex: 2000, display: "flex", alignItems: "center", justifyContent: "center", padding: "20px" }}>
                        <div style={{ background: "#1e293b", borderRadius: "16px", border: "1px solid rgba(255,255,255,0.12)", width: "100%", maxWidth: "520px", padding: "24px", boxShadow: "0 20px 50px rgba(0,0,0,0.5)" }}>
                            <h3 style={{ margin: 0, color: "#fff", marginBottom: "10px" }}>📤 Entregar Herramienta</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.9rem", marginBottom: "15px" }}>
                                Confirmar entrega de <strong>{selectedOrderForDeliver.herramienta_nombre}</strong> a <strong>{selectedOrderForDeliver.user_name}</strong>.
                            </p>
                            
                            <form onSubmit={handleConfirmDeliveryWithNotes}>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem", color: "#fff" }}>
                                        Notas u Observaciones de Entrega (Opcional)
                                    </label>
                                    <textarea 
                                        className="profile-input" 
                                        rows="3" 
                                        placeholder="Ej: Entregado en maletín con 12 piezas, sin novedades..."
                                        value={deliverNotes} 
                                        onChange={e => setDeliverNotes(e.target.value)}
                                        style={{ width: "100%", resize: "vertical" }}
                                    />
                                </div>
                                <div style={{ display: "flex", gap: "10px", justifyContent: "flex-end" }}>
                                    <button type="button" className="btn btn-secondary" onClick={() => setSelectedOrderForDeliver(null)}>
                                        Cancelar
                                    </button>
                                    <button type="submit" className="profile-btn-primary" disabled={loading}>
                                        {loading ? "Entregando..." : "Confirmar Entrega"}
                                    </button>
                                </div>
                            </form>
                        </div>
                    </div>
                )}

                {/* MODAL 2: REGISTRAR DEVOLUCIÓN CON NOTA DE ESTADO */}
                {selectedLoanForReturn && (
                    <div style={{ position: "fixed", top: 0, left: 0, right: 0, bottom: 0, background: "rgba(0,0,0,0.85)", zIndex: 2000, display: "flex", alignItems: "center", justifyContent: "center", padding: "20px" }}>
                        <div style={{ background: "#1e293b", borderRadius: "16px", border: "1px solid rgba(255,255,255,0.12)", width: "100%", maxWidth: "520px", padding: "24px", boxShadow: "0 20px 50px rgba(0,0,0,0.5)" }}>
                            <h3 style={{ margin: 0, color: "#fff", marginBottom: "10px" }}>📥 Asentar Devolución de Herramienta</h3>
                            <p style={{ color: "var(--text-muted)", fontSize: "0.9rem", marginBottom: "15px" }}>
                                Registrando retorno de <strong>{selectedLoanForReturn.herramienta_nombre}</strong> prestada a <strong>{selectedLoanForReturn.user_name}</strong>.
                            </p>
                            
                            <form onSubmit={handleConfirmReturnWithNotes}>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px", fontSize: "0.85rem", color: "#fff" }}>
                                        Estado y Notas de Devolución (Opcional)
                                    </label>
                                    <textarea 
                                        className="profile-input" 
                                        rows="3" 
                                        placeholder="Ej: Devuelto en perfecto estado / Falta llave n°10..."
                                        value={returnNotes} 
                                        onChange={e => setReturnNotes(e.target.value)}
                                        style={{ width: "100%", resize: "vertical" }}
                                    />
                                </div>
                                <div style={{ display: "flex", gap: "10px", justifyContent: "flex-end" }}>
                                    <button type="button" className="btn btn-secondary" onClick={() => setSelectedLoanForReturn(null)}>
                                        Cancelar
                                    </button>
                                    <button type="submit" className="profile-btn-primary" style={{ background: "#10b981", border: "none" }} disabled={loading}>
                                        {loading ? "Asentando..." : "Confirmar Devolución"}
                                    </button>
                                </div>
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
