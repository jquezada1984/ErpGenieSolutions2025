import React from 'react';
import { Row, Col, CardTitle, CardSubtitle } from 'reactstrap';
import ComponentCard from '../components/ComponentCard';
import { APP_BRAND_NAME } from '../constants/brand';

const features = [
  {
    title: 'Multiempresa',
    desc: 'Alcance EMPRESA o GLOBAL, con filtrado por empresa en pantallas y APIs.',
    icon: 'bi-building',
  },
  {
    title: 'Productos y servicios',
    desc: 'Catálogo de ítems, naturaleza, inventario y flujos de compra alineados al negocio.',
    icon: 'bi-box-seam',
  },
  {
    title: 'Menú y permisos',
    desc: 'Secciones y opciones por perfil, cargados desde el gateway y MenuNestJs.',
    icon: 'bi-shield-lock',
  },
  {
    title: 'Carga perezosa',
    desc: 'Rutas con React.lazy y Suspense para mantener el bundle inicial liviano.',
    icon: 'bi-lightning',
  },
] as const;

export function About() {
  return (
    <Row>
      <Col>
        <ComponentCard
          title={APP_BRAND_NAME}
          subtitle={
            <p className="mb-0">
              ERP empresarial: terceros, productos, inventario, bancos, comercial y más — con
              microservicios y multiempresa.
            </p>
          }
        >
          <p className="text-muted mb-0">
            Plataforma interna de gestión. Use el menú superior para navegar entre módulos según
            sus permisos.
          </p>
        </ComponentCard>
        <ComponentCard title="Capacidades">
          <Row>
            {features.map((feature) => (
              <Col lg="6" className="mb-4" key={feature.title}>
                <div>
                  <i className={`bi ${feature.icon} text-primary fs-2`} />
                  <CardTitle tag="h4" className="my-3">
                    {feature.title}
                  </CardTitle>
                  <CardSubtitle className="text-muted col-10">{feature.desc}</CardSubtitle>
                </div>
              </Col>
            ))}
          </Row>
        </ComponentCard>
      </Col>
    </Row>
  );
}

export default About;
