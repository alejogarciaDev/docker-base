import React from "react";
import { Link } from "react-router-dom";

export default function PrivacyPolicy() {
    return (
        <div style={{ display: "flex", flexDirection: "column", minHeight: "100vh" }}>
            <nav className="navbar">
                <Link to="/login" className="navbar-brand">
                    <span>Mi Técnica</span>
                </Link>
                <div className="navbar-menu">
                    <Link to="/login" className="nav-link">Iniciar Sesión</Link>
                    <Link to="/login" className="nav-link">Quiénes Somos</Link>
                </div>
            </nav>

            <div style={{ flexGrow: 1 }}>
                

    
    

    
    <section className="privacy-hero">
        <h1>🛡️ Política de Privacidad</h1>
        <p>Transparencia, seguridad y protección de datos en la plataforma <strong>Mi Técnica</strong>.</p>
        <div className="update-badge">📅 Última actualización: 29 de julio de 2026</div>
    </section>

    
    <main className="privacy-container">
        
        <div className="privacy-card">
            <p>
                La presente Política de Privacidad describe el tratamiento de los datos personales proporcionados por los usuarios en el ecosistema <strong>Mi Técnica</strong> (Sistema Integral de Gestión Educativa Multi-escuela), que incluye el portal central "Mi Técnica", los servidores de backend locales de cada institución, el registro central y sus respectivas aplicaciones o interfaces web.
            </p>
        </div>

        <div className="privacy-card">
            <h2>🏫 1. Responsable del Tratamiento de Datos</h2>
            <p>
                El responsable del tratamiento de los datos es la <strong>Institución Educativa</strong> en la que el usuario se encuentra matriculado o presta servicios.
            </p>
            <p style={{color: 'var(--text-muted)', marginTop: '8px'}}>
                Cada institución administra y gestiona su propia base de datos y configuración independiente, actuando Mi Técnica como la infraestructura del software base de gestión.
            </p>
        </div>

        <div className="privacy-card">
            <h2>📋 2. Datos Personales que Recopilamos</h2>
            <p>Para garantizar el correcto funcionamiento administrativo, académico e institucional, el sistema recopila y almacena la siguiente información:</p>

            <div className="sub-section">
                <h3>🎓 A. Para Alumnos y Tutores</h3>
                <ul>
                    <li><strong>Datos Identificativos:</strong> Nombre completo, apellido y número de Documento Nacional de Identidad (DNI).</li>
                    <li><strong>Datos de Contacto:</strong> Domicilio residencial y correo electrónico institucional/personal.</li>
                    <li><strong>Datos Demográficos:</strong> Fecha de nacimiento.</li>
                    <li><strong>Datos Académicos:</strong> Calificaciones, inasistencias, materias cursadas, tareas entregadas y estado de regularidad.</li>
                </ul>
            </div>

            <div className="sub-section">
                <h3>👨‍🏫 B. Para Docentes y Personal No Docente</h3>
                <ul>
                    <li><strong>Datos Identificativos:</strong> Nombre completo, apellido, DNI y legajo profesional.</li>
                    <li><strong>Datos de Contacto:</strong> Correo electrónico institucional y teléfono.</li>
                    <li><strong>Datos de Gestión:</strong> Asignaturas asignadas, tareas creadas, registro de calificaciones emitidas, control de pañol y recursos didácticos.</li>
                </ul>
            </div>

            <div className="sub-section">
                <h3>💻 C. Información de Uso y Sistema</h3>
                <ul>
                    <li><strong>Credenciales:</strong> Nombre de usuario y contraseña (almacenada de forma segura mediante algoritmos de hashing encriptado).</li>
                    <li><strong>Registros de Actividad (Auditoría):</strong> Dirección IP de acceso, fecha, hora y acciones realizadas dentro de la plataforma.</li>
                    <li><strong>Información de Dispositivos:</strong> Tokens para el envío de notificaciones push.</li>
                </ul>
            </div>
        </div>

        <div className="privacy-card">
            <h2>🎯 3. Finalidad del Tratamiento de los Datos</h2>
            <p>Los datos recopilados se procesan estrictamente para las siguientes finalidades legítimas:</p>
            <ul>
                <li><strong>Gestión Académica:</strong> Registro de notas, asistencias, emisión de boletines, actas de examen y certificados de alumno regular oficiales.</li>
                <li><strong>Operación del Campus Virtual:</strong> Habilitar la entrega de tareas, descarga de material de estudio y comunicación fluida entre docentes y alumnos.</li>
                <li><strong>Gestión de Pañol:</strong> Control de préstamos de herramientas, insumos de taller y recursos didácticos.</li>
                <li><strong>Notificaciones Institucionales:</strong> Enviar alertas en tiempo real sobre novedades escolares, inasistencias y avisos de urgencia.</li>
                <li><strong>Seguridad y Auditoría:</strong> Mantener logs de seguridad para detectar accesos no autorizados.</li>
            </ul>
        </div>

        <div className="privacy-card">
            <h2>⚖️ 4. Legitimación del Tratamiento</h2>
            <p>
                La base legal para el tratamiento de estos datos es el <strong>cumplimiento de una obligación legal y el ejercicio de las funciones educativas públicas/privadas</strong> asignadas a la institución educativa, así como la relación académica formal con el alumno o el contrato laboral del personal.
            </p>
        </div>

        <div className="privacy-card">
            <h2>🔒 5. Resguardo, Seguridad y Confidencialidad</h2>
            <p>Nos tomamos muy en serio la seguridad de los datos personales:</p>
            <ul>
                <li><strong>Almacenamiento Seguro:</strong> Los datos se guardan en bases de datos protegidas con credenciales de acceso restringido.</li>
                <li><strong>Encriptación:</strong> Las contraseñas se almacenan cifradas con hashing seguro (bcrypt).</li>
                <li><strong>Sin Compartir con Terceros:</strong> Los datos personales no se venden, alquilan ni ceden a empresas comerciales.</li>
            </ul>
        </div>

        <div className="privacy-card">
            <h2>🗄️ 6. Conservación de los Datos</h2>
            <ul>
                <li>Los datos académicos e históricos se conservarán de manera permanente en los archivos de la institución educativa para cumplir con las normativas legales de titulación.</li>
                <li>Los accesos temporales y logs de auditoría técnica se depuran periódicamente.</li>
            </ul>
        </div>

        <div className="privacy-card">
            <h2>📜 7. Derechos del Usuario (ARCO)</h2>
            <p>
                Los usuarios tienen derecho a <strong>acceder</strong>, <strong>rectificar</strong>, <strong>suprimir</strong> y <strong>limitar</strong> el tratamiento de sus datos personales. Para ejercer estos derechos, el interesado debe presentar una solicitud formal ante la secretaría académica de la institución educativa correspondiente.
            </p>
        </div>

        <div style={{textAlign: 'center', marginTop: '32px'}}>
            <a href="index.html" className="btn btn-primary" style={{padding: '12px 28px', textDecoration: 'none', fontWeight: '700'}}>
                ⬅ Regresar al Portal Principal
            </a>
        </div>

    </main>

    
    <footer>
        <div className="footer-container">
            <div className="footer-section">
                <h4>Mi Técnica</h4>
                <p>Plataforma de Gestión Educativa e Institucional para Escuelas Técnicas.</p>
            </div>
            <div className="footer-section">
                <h4>Navegación</h4>
                <ul>
                    <li><a href="index.html">Inicio / Login</a></li>
                    <li><a href="POLITICA_DE_PRIVACIDAD.html">Política de Privacidad</a></li>
                </ul>
            </div>
        </div>
        <div className="footer-bottom">
            <p>© 2026 Mi Técnica | Todos los derechos reservados.</p>
        </div>
    </footer>


            </div>

            <footer className="footer-react">
                <div className="footer-container-react">
                    <div className="footer-section-react">
                        <h4>Sobre nosotros</h4>
                        <p>Plataforma de gestión educativa e institucional - Mi Técnica.</p>
                    </div>
                    <div className="footer-section-react">
                        <h4>Enlaces</h4>
                        <ul>
                            <li><Link to="/login">Inicio / Login</Link></li>
                            <li><Link to="/login">Quiénes Somos</Link></li>
                            <li><Link to="/politica-privacidad">Política de Privacidad</Link></li>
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
