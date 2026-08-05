import React, { useState, useEffect } from "react";
import { Link } from "react-router-dom";
import { getPanelesAutorizadosUser, logoutUser } from "../utils/auth";

export default function Sidebar({ isOpen, onClose }) {
    const [user, setUser] = useState({});
    const [authorizedPanels, setAuthorizedPanels] = useState([]);

    useEffect(() => {
        const u = JSON.parse(localStorage.getItem("user") || "{}");
        setUser(u);
        setAuthorizedPanels(getPanelesAutorizadosUser(u));
    }, []);

    const driveUrl = user.drive_url || user.driveUrl || "https://drive.google.com/";

    return (
        <>
            <div 
                className={`sidebar-backdrop ${isOpen ? "open" : ""}`} 
                onClick={onClose}
            ></div>
            
            <aside className={`sidebar-drawer ${isOpen ? "open" : ""}`}>
                <div className="sidebar-header">
                    <h3 className="sidebar-title">Mi Técnica Navigation</h3>
                    <button className="sidebar-close-btn" onClick={onClose}>✕</button>
                </div>

                <div className="sidebar-section-title">Mis Paneles Autorizados</div>
                <div className="sidebar-nav-list">
                    {authorizedPanels.map((p) => {
                        const currentPath = window.location.pathname;
                        const isCurrent = currentPath === p.url;
                        return (
                            <Link 
                                key={p.id} 
                                to={p.url} 
                                className="sidebar-nav-item"
                                onClick={onClose}
                                style={{ 
                                    color: isCurrent ? "var(--accent-gold)" : "",
                                    fontWeight: isCurrent ? "bold" : "" 
                                }}
                            >
                                {isCurrent ? '⭐ ' : ''}{p.name}
                            </Link>
                        );
                    })}
                </div>

                <div className="sidebar-section-title">Herramientas y Nube</div>
                <div className="sidebar-nav-list">
                    <a href={driveUrl} target="_blank" rel="noopener noreferrer" className="sidebar-nav-item">
                        ☁️ Mi Drive / Documentos
                    </a>
                </div>

                <div className="sidebar-section-title">Cuenta y Sesión</div>
                <div className="sidebar-nav-list">
                    <button className="sidebar-nav-item" onClick={logoutUser} style={{ color: "#ef4444", background: "none", border: "none", width: "100%", textAlign: "left", cursor: "pointer" }}>
                        🚪 Cerrar Sesión
                    </button>
                </div>
            </aside>
        </>
    );
}
