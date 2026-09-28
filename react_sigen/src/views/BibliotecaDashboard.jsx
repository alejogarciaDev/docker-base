import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function BibliotecaDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [activeTab, setActiveTab] = useState("prestamos");
    
    // Core records states
    const [libros, setLibros] = useState([]);
    const [prestamos, setPrestamos] = useState([]);
    const [alumnos, setAlumnos] = useState([]);
    
    // Forms: Create Book
    const [newTitle, setNewTitle] = useState("");
    const [newAuthor, setNewAuthor] = useState("");
    const [newIsbn, setNewIsbn] = useState("");
    const [newCopies, setNewCopies] = useState(1);

    // Forms: Create Loan
    const [selectedBookId, setSelectedBookId] = useState("");
    const [selectedAlumnoId, setSelectedAlumnoId] = useState("");

    // Profile states
    const [nombre, setNombre] = useState("");
    const [apellido, setApellido] = useState("");
    const [dni, setDni] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");

    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);
    const [bibliotecarioInfo, setBibliotecarioInfo] = useState(null);

    useEffect(() => {
        loadData();
    }, []);

    const loadData = async () => {
        try {
            const user = JSON.parse(localStorage.getItem("user") || "{}");
            setBibliotecarioInfo(user);

            // Rellenar datos de perfil
            const nameParts = user.name ? user.name.split(" ") : ["", ""];
            setNombre(nameParts[0] || "");
            setApellido(nameParts.slice(1).join(" ") || "");
            setDni(user.dni || "");

            // Cargar Libros, Préstamos y Alumnos
            const lb = await apiFetch("/biblioteca/libros");
            setLibros(lb);

            const pr = await apiFetch("/biblioteca/prestamos");
            setPrestamos(pr);

            const al = await apiFetch("/alumnos/");
            setAlumnos(al);
        } catch (e) {
            console.error("Error cargando biblioteca escolar:", e);
        }
    };

    const handleCreateBook = async (e) => {
        e.preventDefault();
        setMsg({ text: "Agregando libro...", type: "info" });

        try {
            await apiFetch("/biblioteca/libros/", {
                method: "POST",
                body: JSON.stringify({
                    titulo: newTitle,
                    autor: newAuthor,
                    isbn: newIsbn || null,
                    copias_totales: parseInt(newCopies)
                })
            });
            setMsg({ text: "✓ Libro agregado con éxito al catálogo.", type: "success" });
            setNewTitle("");
            setNewAuthor("");
            setNewIsbn("");
            setNewCopies(1);
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleCreateLoan = async (e) => {
        e.preventDefault();
        if (!selectedBookId || !selectedAlumnoId) return;
        setMsg({ text: "Procesando préstamo...", type: "info" });

        try {
            const student = alumnos.find(a => a.id === parseInt(selectedAlumnoId));
            const targetUserId = student ? (student.user_id || student.id) : parseInt(selectedAlumnoId);

            await apiFetch("/biblioteca/prestamos/", {
                method: "POST",
                body: JSON.stringify({
                    libro_id: parseInt(selectedBookId),
                    user_id: targetUserId
                })
            });
            setMsg({ text: "✓ Préstamo registrado con éxito.", type: "success" });
            setSelectedBookId("");
            setSelectedAlumnoId("");
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handlePrepareBook = async (prestamoId) => {
        setMsg({ text: "Notificando que el libro está listo...", type: "info" });
        try {
            await apiFetch(`/biblioteca/prestamos/${prestamoId}/preparar`, {
                method: "POST"
            });
            setMsg({ text: "✓ Libro marcado como 'Listo para retirar' y notificación enviada al usuario.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleDeliverBook = async (prestamoId) => {
        setMsg({ text: "Registrando entrega física...", type: "info" });
        try {
            await apiFetch(`/biblioteca/prestamos/${prestamoId}/entregar`, {
                method: "POST"
            });
            setMsg({ text: "✓ Libro marcado como en préstamo activo.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    const handleReturnBook = async (prestamoId) => {
        setMsg({ text: "Registrando devolución...", type: "info" });
        try {
            await apiFetch(`/biblioteca/prestamos/${prestamoId}/devolver`, {
                method: "POST"
            });
            setMsg({ text: "✓ Libro devuelto. Copia ingresada de nuevo al stock.", type: "success" });
            loadData();
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        }
    };

    // --- ACCIONES DE PERFIL ---
    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        if (!bibliotecarioInfo) return;
        setLoading(true);
        setMsg({ text: "Actualizando datos...", type: "info" });

        try {
            await apiFetch(`/users/${bibliotecarioInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    name: `${nombre} ${apellido}`,
                    dni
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

    return (
        <div className="dashboard-layout" style={{ minHeight: "100vh", display: "flex", flexDirection: "column" }}>
            <Header title="Biblioteca Escolar" onMenuToggle={() => setSidebarOpen(!sidebarOpen)} onProfileClick={() => setActiveTab("perfil")} />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />
            
            <main className="container" style={{ flexGrow: 1, padding: "20px" }}>
                <div className="campus-tabs" style={{ marginBottom: "20px" }}>
                    <button className={activeTab === "prestamos" ? "active" : ""} onClick={() => setActiveTab("prestamos")}>
                        📖 Gestión de Préstamos
                    </button>
                    <button className={activeTab === "catalogo" ? "active" : ""} onClick={() => setActiveTab("catalogo")}>
                        📚 Catálogo / Registrar Libros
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

                {/* TAB 1: GESTIÓN DE PRÉSTAMOS */}
                {activeTab === "prestamos" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Registrar Préstamo */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Registrar Nuevo Préstamo</h3>
                            <form onSubmit={handleCreateLoan} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "15px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Seleccione Libro</label>
                                    <select className="profile-input" value={selectedBookId} onChange={e => setSelectedBookId(e.target.value)} required>
                                        <option value="">Seleccione un libro...</option>
                                        {libros.map(l => (
                                            <option key={l.id} value={l.id} disabled={(l.copias_disponibles !== undefined ? l.copias_disponibles : l.copias) <= 0}>
                                                {l.titulo} (Disponibles: {l.copias_disponibles !== undefined ? l.copias_disponibles : l.copias})
                                            </option>
                                        ))}
                                    </select>
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "6px" }}>Alumno Solicitante</label>
                                    <select className="profile-input" value={selectedAlumnoId} onChange={e => setSelectedAlumnoId(e.target.value)} required>
                                        <option value="">Seleccione un alumno...</option>
                                        {alumnos.map(a => (
                                            <option key={a.id} value={a.id}>
                                                {a.nombre} {a.apellido} (DNI: {a.dni})
                                            </option>
                                        ))}
                                    </select>
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Registrar Préstamo</button>
                            </form>
                        </div>

                        {/* Listado Préstamos y Solicitudes */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Gestión de Solicitudes y Préstamos</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "12px", maxHeight: "450px", overflowY: "auto" }}>
                                {prestamos.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>No hay préstamos ni solicitudes en curso.</p>
                                ) : (
                                    prestamos.map(p => {
                                        const st = p.estado || (p.devuelto ? "devuelto" : "prestado");
                                        return (
                                            <div key={p.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
                                                <div>
                                                    <div style={{ display: "flex", alignItems: "center", gap: "8px" }}>
                                                        <h4 style={{ margin: 0 }}>{p.libro_titulo || `Libro #${p.libro_id}`}</h4>
                                                        {st === "solicitado" && (
                                                            <span style={{ background: "#eab30822", color: "#eab308", border: "1px solid #eab30844", padding: "2px 8px", borderRadius: "12px", fontSize: "0.75rem", fontWeight: "bold" }}>🟡 Solicitado</span>
                                                        )}
                                                        {st === "listo_para_retirar" && (
                                                            <span style={{ background: "#3b82f622", color: "#3b82f6", border: "1px solid #3b82f644", padding: "2px 8px", borderRadius: "12px", fontSize: "0.75rem", fontWeight: "bold" }}>🔵 Listo para retirar</span>
                                                        )}
                                                        {st === "prestado" && (
                                                            <span style={{ background: "#22c55e22", color: "#22c55e", border: "1px solid #22c55e44", padding: "2px 8px", borderRadius: "12px", fontSize: "0.75rem", fontWeight: "bold" }}>🟢 En préstamo</span>
                                                        )}
                                                        {st === "devuelto" && (
                                                            <span style={{ background: "#64748b22", color: "#94a3b8", border: "1px solid #64748b44", padding: "2px 8px", borderRadius: "12px", fontSize: "0.75rem" }}>⚪ Devuelto</span>
                                                        )}
                                                    </div>
                                                    <span style={{ fontSize: "0.85rem", color: "var(--text-muted)", display: "block", marginTop: "4px" }}>
                                                        Solicitante: {p.user_name || `Usuario #${p.user_id}`} {p.fecha_prestamo ? `| Fecha: ${p.fecha_prestamo}` : ""}
                                                    </span>
                                                </div>

                                                <div style={{ display: "flex", gap: "6px" }}>
                                                    {st === "solicitado" && (
                                                        <button onClick={() => handlePrepareBook(p.id)} className="btn btn-primary" style={{ padding: "6px 12px", fontSize: "0.8rem", background: "#3b82f6" }}>
                                                            📦 Listo p/ Retirar
                                                        </button>
                                                    )}
                                                    {st === "listo_para_retirar" && (
                                                        <button onClick={() => handleDeliverBook(p.id)} className="btn btn-primary" style={{ padding: "6px 12px", fontSize: "0.8rem", background: "#10b981" }}>
                                                            🤝 Entregar
                                                        </button>
                                                    )}
                                                    {st === "prestado" && (
                                                        <button onClick={() => handleReturnBook(p.id)} className="btn btn-primary" style={{ padding: "6px 12px", fontSize: "0.8rem", background: "#ef4444" }}>
                                                            ↩️ Devolver
                                                        </button>
                                                    )}
                                                </div>
                                            </div>
                                        );
                                    })
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 2: CATÁLOGO Y ALTA DE LIBROS */}
                {activeTab === "catalogo" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))", gap: "20px" }}>
                        {/* Agregar Libro */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Registrar Nuevo Libro</h3>
                            <form onSubmit={handleCreateBook} style={{ marginTop: "15px" }}>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "4px" }}>Título</label>
                                    <input type="text" className="profile-input" value={newTitle} onChange={e => setNewTitle(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "4px" }}>Autor</label>
                                    <input type="text" className="profile-input" value={newAuthor} onChange={e => setNewAuthor(e.target.value)} required />
                                </div>
                                <div style={{ marginBottom: "12px" }}>
                                    <label style={{ display: "block", marginBottom: "4px" }}>ISBN</label>
                                    <input type="text" className="profile-input" value={newIsbn} onChange={e => setNewIsbn(e.target.value)} />
                                </div>
                                <div style={{ marginBottom: "20px" }}>
                                    <label style={{ display: "block", marginBottom: "4px" }}>Copias Iniciales</label>
                                    <input type="number" className="profile-input" value={newCopies} onChange={e => setNewCopies(e.target.value)} min={1} required />
                                </div>
                                <button type="submit" className="profile-btn-primary" style={{ width: "100%" }}>Cargar al Catálogo</button>
                            </form>
                        </div>

                        {/* Listado Catálogo */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>Catálogo de Libros</h3>
                            <div style={{ marginTop: "15px", display: "grid", gap: "10px", maxHeight: "500px", overflowY: "auto" }}>
                                {libros.length === 0 ? (
                                    <p style={{ color: "var(--text-muted)" }}>Catálogo vacío.</p>
                                ) : (
                                    libros.map(l => (
                                        <div key={l.id} style={{ padding: "12px", background: "rgba(255,255,255,0.02)", border: "1px solid rgba(255,255,255,0.05)", borderRadius: "8px" }}>
                                            <h4 style={{ margin: 0, color: "#fff" }}>{l.titulo}</h4>
                                            <span style={{ fontSize: "0.85rem", color: "var(--text-muted)" }}>Autor: {l.autor} | ISBN: {l.isbn || "N/A"}</span>
                                            <div style={{ marginTop: "5px", fontSize: "0.8rem", color: "var(--accent-color)" }}>
                                                Disponibles: {l.copias_disponibles !== undefined ? l.copias_disponibles : l.copias} / Totales: {l.copias}
                                            </div>
                                        </div>
                                    ))
                                )}
                            </div>
                        </div>
                    </div>
                )}

                {/* TAB 3: MI PERFIL */}
                {activeTab === "perfil" && (
                    <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "20px" }}>
                        {/* Editar Datos Personales */}
                        <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                            <h3>👤 Mis Datos de Bibliotecario</h3>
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
