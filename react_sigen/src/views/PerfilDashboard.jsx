import React, { useState, useEffect } from "react";
import Header from "../components/Header";
import Sidebar from "../components/Sidebar";
import { apiFetch } from "../utils/api";

export default function PerfilDashboard() {
    const [sidebarOpen, setSidebarOpen] = useState(false);
    const [userInfo, setUserInfo] = useState(null);
    const [nombre, setNombre] = useState("");
    const [apellido, setApellido] = useState("");
    const [dni, setDni] = useState("");
    const [email, setEmail] = useState("");
    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");
    const [msg, setMsg] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    useEffect(() => {
        loadUserData();
    }, []);

    const loadUserData = async () => {
        try {
            const storedUser = JSON.parse(localStorage.getItem("user") || "{}");
            setUserInfo(storedUser);

            const nameParts = storedUser.name ? storedUser.name.split(" ") : ["", ""];
            setNombre(nameParts[0] || "");
            setApellido(nameParts.slice(1).join(" ") || "");
            setDni(storedUser.dni || "");
            setEmail(storedUser.email || "");

            // Intentar obtener datos frescos del backend me
            try {
                const freshUser = await apiFetch("/auth/me");
                if (freshUser) {
                    setUserInfo(freshUser);
                    localStorage.setItem("user", JSON.stringify(freshUser));
                    const parts = freshUser.name ? freshUser.name.split(" ") : ["", ""];
                    setNombre(parts[0] || "");
                    setApellido(parts.slice(1).join(" ") || "");
                    setDni(freshUser.dni || "");
                    setEmail(freshUser.email || "");
                }
            } catch (_) {}
        } catch (e) {
            console.error("Error cargando perfil:", e);
        }
    };

    const handleUpdateProfile = async (e) => {
        e.preventDefault();
        setLoading(true);
        setMsg({ text: "Actualizando información de perfil...", type: "info" });

        try {
            const fullName = `${nombre.trim()} ${apellido.trim()}`.trim();
            await apiFetch(`/users/${userInfo.id}`, {
                method: "PUT",
                body: JSON.stringify({
                    name: fullName,
                    dni: dni.trim()
                })
            });

            const updatedUser = { ...userInfo, name: fullName, dni: dni.trim() };
            setUserInfo(updatedUser);
            localStorage.setItem("user", JSON.stringify(updatedUser));

            setMsg({ text: "✓ ¡Perfil actualizado con éxito!", type: "success" });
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
            setMsg({ text: "✓ ¡Contraseña modificada correctamente!", type: "success" });
            setOldPassword("");
            setNewPassword("");
        } catch (err) {
            setMsg({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    const roleName = userInfo?.role_name || userInfo?.role || "Usuario";

    return (
        <div className="dashboard-layout">
            <Header onOpenMenu={() => setSidebarOpen(true)} title="Mi Perfil de Usuario" />
            <Sidebar isOpen={sidebarOpen} onClose={() => setSidebarOpen(false)} />

            <main className="dashboard-content" style={{ padding: "30px", maxWidth: "900px", margin: "0 auto" }}>
                <div style={{ marginBottom: "25px", display: "flex", alignItems: "center", gap: "20px", background: "var(--card-bg)", padding: "20px", borderRadius: "16px", border: "1px solid rgba(255,255,255,0.05)" }}>
                    <div style={{ width: "70px", height: "70px", borderRadius: "50%", background: "var(--accent-color)", display: "flex", alignItems: "center", justifyContent: "center", fontSize: "2rem", color: "#fff", fontWeight: "bold" }}>
                        {(nombre[0] || "U").toUpperCase()}
                    </div>
                    <div>
                        <h2 style={{ margin: 0, color: "#fff" }}>{nombre} {apellido}</h2>
                        <span style={{ color: "var(--accent-gold)", fontWeight: "bold", fontSize: "0.9rem", textTransform: "capitalize" }}>
                            Rol: {roleName}
                        </span>
                        <div style={{ fontSize: "0.85rem", color: "var(--text-muted)", marginTop: "4px" }}>
                            📧 {email} {dni ? `| DNI: ${dni}` : ""}
                        </div>
                    </div>
                </div>

                {msg.text && (
                    <div style={{
                        padding: "12px 18px",
                        borderRadius: "10px",
                        marginBottom: "20px",
                        background: msg.type === "success" ? "rgba(34, 197, 94, 0.15)" : msg.type === "error" ? "rgba(239, 68, 68, 0.15)" : "rgba(59, 130, 246, 0.15)",
                        border: `1px solid ${msg.type === "success" ? "#22c55e" : msg.type === "error" ? "#ef4444" : "#3b82f6"}`,
                        color: msg.type === "success" ? "#4ade80" : msg.type === "error" ? "#f87171" : "#60a5fa"}
                    }>
                        {msg.text}
                    </div>
                )}

                <div style={{ display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(350px, 1fr))", gap: "25px" }}>
                    {/* Tarjeta 1: Datos Personales */}
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <h3 style={{ borderBottom: "1px solid rgba(255,255,255,0.08)", paddingBottom: "10px", marginBottom: "20px" }}>
                            📝 Editar Datos Personales
                        </h3>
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
                                <input type="text" className="profile-input" value={dni} onChange={e => setDni(e.target.value)} placeholder="Ingrese su DNI" />
                            </div>
                            <button type="submit" className="profile-btn-primary" disabled={loading} style={{ width: "100%" }}>
                                {loading ? "Guardando..." : "Guardar Cambios"}
                            </button>
                        </form>
                    </div>

                    {/* Tarjeta 2: Cambiar Contraseña */}
                    <div className="info-card" style={{ padding: "25px", background: "var(--card-bg)" }}>
                        <h3 style={{ borderBottom: "1px solid rgba(255,255,255,0.08)", paddingBottom: "10px", marginBottom: "20px" }}>
                            🔒 Seguridad y Contraseña
                        </h3>
                        <form onSubmit={handleChangePassword}>
                            <div style={{ marginBottom: "15px" }}>
                                <label style={{ display: "block", marginBottom: "6px" }}>Contraseña Actual</label>
                                <input type="password" className="profile-input" value={oldPassword} onChange={e => setOldPassword(e.target.value)} required />
                            </div>
                            <div style={{ marginBottom: "20px" }}>
                                <label style={{ display: "block", marginBottom: "6px" }}>Nueva Contraseña</label>
                                <input type="password" className="profile-input" value={newPassword} onChange={e => setNewPassword(e.target.value)} required minLength={6} />
                            </div>
                            <button type="submit" className="profile-btn-primary" disabled={loading} style={{ width: "100%", background: "#3b82f6" }}>
                                {loading ? "Procesando..." : "Actualizar Contraseña"}
                            </button>
                        </form>
                    </div>
                </div>
            </main>
        </div>
    );
}
