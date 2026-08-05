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
    
    // Forms states
    const [newCatName, setNewCatName] = useState("");
    const [newToolName, setNewToolName] = useState("");
    const [newToolBarcode, setNewToolBarcode] = useState("");
    const [newToolCat, setNewToolCat] = useState("");
    const [newToolStock, setNewToolStock] = useState(1);
    
    // Returns & Manual Loan states
    const [returnBarcode, setReturnBarcode] = useState("");
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadAllData();
    }, []);

    const loadAllData = async () => {
        try {
            const cats = await apiFetch("/categories/types");
            setCategories(cats);

            const tl = await apiFetch("/categories/tools");
            setTools(tl);

            const sol = await apiFetch("/orders/pending"); // Solicitudes / pedidos activos
            setSolicitudes(sol);

            const pr = await apiFetch("/loans/active"); // Préstamos pendientes de devolución
            setPrestamosActivos(pr);

            const hist = await apiFetch("/loans"); // Historial de todos los préstamos
            setHistorialPrestamos(hist);
        } catch (e) {
            console.error("Error cargando pañol:", e);
        }
    };

    const handleCreateCategory = async (e) => {
        e.preventDefault();
        if (!newCatName) return;
        setMsg({ text: "Creando categoría...", type: "info" });
        try {
            await apiFetch("/categories/types", {
                method: "POST",
                body: JSON.stringify({ nombre: newCatName })
            });
            setMsg({ text: "✓ Categoría creada.", type: "success" });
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
            await apiFetch("/categories/tools", {
                method: "POST",
                body: JSON.stringify({
                    nombre: newToolName,
                    codigo_barras: newToolBarcode,
                    categoria_id: parseInt(newToolCat),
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

    const handleConfirmDelivery = async (pedidoId) => {
        setMsg({ text: "Entregando herramientas...", type: "info" });
        try {
            await apiFetch(`/orders/${pedidoId}/deliver`, { method: "POST" });
            setMsg({ text: "✓ Pedido entregado y marcado como activo.", type: "success" });
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleReturnTool = async (e) => {
        e.preventDefault();
        if (!returnBarcode) return;
        setMsg({ text: "Devolviendo herramienta...", type: "info" });
        try {
            await apiFetch("/loans/return-by-barcode", {
                method: "POST",
                body: JSON.stringify({ codigo_barras: returnBarcode })
            });
            setMsg({ text: "✓ Devolución asentada con éxito.", type: "success" });
            setReturnBarcode("");
            loadAllData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // FUNCIÓN DE EXPORTACIÓN A EXCEL (CSV COMPATIBLE)
    const handleExportExcel = () => {
        if (historialPrestamos.length === 0) {
            setMsg({ text: "No hay préstamos para exportar.", type: "error" });
            return;
        }

        const headers = ["ID Prestamo", "Herramienta", "Cantidad", "Solicitante", "Panolero (Registro)", "Fecha Prestamo", "Fecha Devolucion", "Estado"];
        
        // Mapear los datos de los préstamos
        const rows = historialPrestamos.map(p => [
            p.id,
            `"${p.tool_name.replace(/"/g, '""')}"`,
            p.quantity,
            `"${p.user_name.replace(/"/g, '""')}"`,
            `"${p.panolero_name.replace(/"/g, '""')}"`,
            p.borrowed_at,
            p.returned_at,
            p.status
        ]);

        // Unir encabezados y filas
        const csvContent = [headers.join(","), ...rows.map(e => e.join(","))].join("\n");

        // Crear blob de descarga con codificación UTF-8 BOM para soporte Excel nativo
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

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Pañol y Herramientas" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "pedidos" ? "active" : ""} onClick={() => setActiveTab("pedidos")}>
                        📥 Gestión de Pedidos
                    </button>
                    <button className={activeTab === "inventario" ? "active" : ""} onClick={() => setActiveTab("inventario")}>
                        🔧 Inventario / Herramientas
                    </button>
                    <button className={activeTab === "devolucion" ? "active" : ""} onClick={() => setActiveTab("devolucion")}>
                        🔄 Retornos y Código de Barras
                    </button>
                    <button className={activeTab === "auditoria" ? "active" : ""} onClick={() => setActiveTab("auditoria")}>
                        📊 Auditoría e Historial (Excel)
                    </button>
                </div>

                {msg.text && (
                    <div className={`alert alert-${msg.type}`} style={{ marginBottom: "20px" }}>
                        {msg.text}
                    </div>
                )}

                {/* TAB 1: PEDIDOS */}
                {activeTab === "pedidos" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Pedidos Pendientes de Entrega</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px" }}>
                                {solicitudes.length === 0 ? (
                                    <p>No hay solicitudes pendientes.</p>
                                ) : (
                                    solicitudes.map(s => (
                                        <div key={s.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                            <div>
                                                <h4 style={{ margin: 0 }}>{s.herramienta_nombre || `Herramienta #${s.herramienta_id}`}</h4>
                                                <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>Solicitante: {s.user_name || `Usuario #${s.user_id}`}</span>
                                            </div>
                                            <button onClick={() => handleConfirmDelivery(s.id)} className="btn btn-primary" style={{ padding: "6px 12px", fontSize: "0.8rem" }}>
                                                Entregar
                                            </button>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Préstamos Activos (Sin Devolver)</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px" }}>
                                {prestamosActivos.length === 0 ? (
                                    <p>No hay préstamos activos en curso.</p>
                                ) : (
                                    prestamosActivos.map(p => (
                                        <div key={p.id} style={{ padding: "12px", borderBottom: "1px solid rgba(255,255,255,0.05)" }}>
                                            <h4 style={{ margin: 0 }}>{p.herramienta_nombre}</h4>
                                            <span style={{ fontSize: "0.8rem", color: "var(--text-muted)" }}>Retirado por: {p.user_name} | ID Préstamo: {p.id}</span>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 2: INVENTARIO */}
                {activeTab === "inventario" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Añadir Herramienta</h3>
                            <form onSubmit={handleCreateTool} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre</label>
                                    <input type="text" className="profile-input" value={newToolName} onChange={e => setNewToolName(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Código de Barras</label>
                                    <input type="text" className="profile-input" value={newToolBarcode} onChange={e => setNewToolBarcode(e.target.value)} />
                                </div>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Categoría</label>
                                    <select className="profile-input" value={newToolCat} onChange={e => setNewToolCat(e.target.value)} required>
                                        <option value="">Seleccione categoría</option>
                                        {categories.map(c => (
                                            <option key={c.id} value={c.id}>{c.nombre}</option>
                                        ))}
                                    </select>
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Stock Inicial</label>
                                    <input type="number" className="profile-input" value={newToolStock} onChange={e => setNewToolStock(e.target.value)} min={1} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Agregar Herramienta</button>
                            </form>
                        </div>

                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Crear Categoría</h3>
                            <form onSubmit={handleCreateCategory} style={{ marginTop: "15px", marginBottom: "30px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Nombre de Categoría</label>
                                    <input type="text" className="profile-input" value={newCatName} onChange={e => setNewCatName(e.target.value)} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Registrar Categoría</button>
                            </form>

                            <h3>Categorías Registradas</h3>
                            <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", marginTop: "12px" }}>
                                {categories.map(c => (
                                    <span key={c.id} style={{ background: "rgba(255,255,255,0.05)", border: "1px solid rgba(255,255,255,0.08)", padding: "6px 12px", borderRadius: "20px", fontSize: "0.85rem" }}>
                                        📁 {c.nombre}
                                    </span>
                                ))}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 3: RETORNOS */}
                {activeTab === "devolucion" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)", maxWidth: "500px", margin: "0 auto" }}>
                        <h3>Escanear Código de Barras</h3>
                        <p style={{ color: "var(--text-muted)", fontSize: "0.9rem", marginTop: "5px" }}>Pasa la herramienta por el lector o escribe su identificador de barras manualmente para asentar la devolución.</p>
                        
                        <form onSubmit={handleReturnTool} style={{ marginTop: "20px" }}>
                            <div style={{ marginBottom: "20px" }}>
                                <label style={{ display: "block", marginBottom: "8px", fontWeight: "bold" }}>Código de Barras</label>
                                <input 
                                    type="text" 
                                    className="profile-input" 
                                    value={returnBarcode} 
                                    onChange={e => setReturnBarcode(e.target.value)} 
                                    placeholder="Enfoque aquí el cursor antes de escanear..."
                                    required 
                                    autoFocus
                                />
                            </div>
                            <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Registrar Devolución</button>
                        </form>
                    </div>
                )}

                {/* TAB 4: AUDITORÍA E HISTORIAL EXCEL */}
                {activeTab === "auditoria" && (
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: "20px", flexWrap: "wrap", gap: "10px" }}>
                            <div>
                                <h3>Historial de Auditoría de Préstamos</h3>
                                <p style={{ color: "var(--text-muted)", fontSize: "0.85rem", marginTop: "4px" }}>Verifique todas las herramientas prestadas, el solicitante y el pañolero responsable del registro.</p>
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
                                        <th style={{ padding: "12px" }}>Pañolero (Registró)</th>
                                        <th style={{ padding: "12px" }}>Fecha Préstamo</th>
                                        <th style={{ padding: "12px" }}>Fecha Devolución</th>
                                        <th style={{ padding: "12px" }}>Estado</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    {historialPrestamos.length === 0 ? (
                                        <tr>
                                            <td colSpan="8" style={{ textStyle: "center", padding: "20px", color: "var(--text-muted)" }}>No hay registros de préstamos históricos.</td>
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
                                                <td style={{ padding: "12px" }}>{p.returned_at}</td>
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
