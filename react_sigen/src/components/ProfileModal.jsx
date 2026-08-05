import React, { useState } from "react";
import { apiFetch } from "../utils/api";

export default function ProfileModal({ isOpen, onClose, user }) {
    if (!isOpen) return null;

    const [oldPassword, setOldPassword] = useState("");
    const [newPassword, setNewPassword] = useState("");
    const [message, setMessage] = useState({ text: "", type: "" });
    const [loading, setLoading] = useState(false);

    let roleLabel = user.role_name || "Usuario";
    if (typeof roleLabel === "string" && roleLabel.length > 0) {
        roleLabel = roleLabel.charAt(0).toUpperCase() + roleLabel.slice(1);
    }

    const handleSubmit = async (e) => {
        e.preventDefault();
        setLoading(true);
        setMessage({ text: "Guardando cambios...", type: "info" });

        try {
            await apiFetch("/auth/me/change-password", {
                method: "PUT",
                body: JSON.stringify({
                    old_password: oldPassword,
                    new_password: newPassword
                })
            });
            setMessage({ text: "✓ ¡Contraseña actualizada con éxito!", type: "success" });
            setOldPassword("");
            setNewPassword("");
            setTimeout(() => {
                onClose();
                setMessage({ text: "", type: "" });
            }, 1500);
        } catch (err) {
            setMessage({ text: "❌ " + err.message, type: "error" });
        } finally {
            setLoading(false);
        }
    };

    return (
        <div className="profile-modal show" onClick={onClose}>
            <div className="profile-modal-content" onClick={(e) => e.stopPropagation()}>
                <div className="profile-modal-header">
                    <span className="profile-modal-title">👤 Perfil de Usuario</span>
                    <button className="profile-close-btn" onClick={onClose}>✕</button>
                </div>
                
                <div style={{ marginBottom: "25px", background: "rgba(255, 255, 255, 0.02)", padding: "15px", borderRadius: "8px", border: "1px solid rgba(255, 255, 255, 0.05)" }}>
                    <div className="profile-info-item">
                        <span className="profile-info-label">Nombre Completo</span>
                        <span className="profile-info-value">{user.name || "Cargando..."}</span>
                    </div>
                    <div className="profile-info-item">
                        <span className="profile-info-label">Correo Electrónico</span>
                        <span className="profile-info-value">{user.email || ""}</span>
                    </div>
                    <div className="profile-info-item">
                        <span className="profile-info-label">Rol</span>
                        <span className="profile-info-value" style={{ color: "#f39c12", fontWeight: "bold" }}>{roleLabel}</span>
                    </div>
                </div>
                
                <h4 style={{ marginBottom: "15px", fontWeight: "bold", fontSize: "1rem", borderBottom: "1px solid rgba(255, 255, 255, 0.05)", paddingBottom: "8px" }}>
                    🔑 Cambiar Contraseña
                </h4>
                
                <form onSubmit={handleSubmit}>
                    <div className="profile-form-group">
                        <label className="profile-form-label">Contraseña Actual</label>
                        <input 
                            type="password" 
                            className="profile-input" 
                            value={oldPassword}
                            onChange={(e) => setOldPassword(e.target.value)}
                            required 
                        />
                    </div>
                    <div className="profile-form-group">
                        <label className="profile-form-label">Nueva Contraseña</label>
                        <input 
                            type="password" 
                            className="profile-input" 
                            value={newPassword}
                            onChange={(e) => setNewPassword(e.target.value)}
                            minLength={6} 
                            required 
                        />
                    </div>
                    
                    <button type="submit" className="profile-btn-primary" disabled={loading}>
                        {loading ? "Guardando..." : "Actualizar Contraseña"}
                    </button>
                    
                    {message.text && (
                        <div 
                            style={{ 
                                marginTop: "12px", 
                                fontSize: "0.9rem", 
                                textAlign: "center",
                                color: message.type === "success" ? "#10b981" : message.type === "error" ? "#ef4444" : "#9ca3af"
                            }}
                        >
                            {message.text}
                        </div>
                    )}
                </form>
            </div>
        </div>
    );
}
