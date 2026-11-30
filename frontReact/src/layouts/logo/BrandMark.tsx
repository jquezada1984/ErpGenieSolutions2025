import React, { useState } from 'react';
import { APP_BRAND_NAME } from '../../constants/brand';
import KorvenaLogo from '../../assets/images/logos/korvena-logo.png?url';
import KorvenaMarkPng from '../../assets/images/logos/korvena-mark.png?url';

/** SVG en public/: siempre resoluble sin bundler. */
const KorvenaMarkSvg = `${import.meta.env.BASE_URL}korvena-mark.svg`;

type Props = {
  /** Reservado (header oscuro vs claro) */
  light?: boolean;
  /** Solo la marca K (sidebar mini) */
  hideText?: boolean;
  /** Marca + texto (ideal en fondos claros; evita el PNG con fondo negro) */
  wordmark?: boolean;
  className?: string;
  textClassName?: string;
  height?: number;
};

/**
 * Marca KORVENA: logo oficial (K + wordmark) o solo la K.
 * Usa ?url de Vite; si el PNG falla, cae a SVG / texto.
 */
const BrandMark: React.FC<Props> = ({
  hideText = false,
  wordmark = false,
  className = 'd-flex align-items-center gap-2',
  textClassName = '',
  height = 36,
}) => {
  // En wordmark (login) priorizar SVG público para no depender del PNG.
  const [markSrc, setMarkSrc] = useState(
    wordmark ? KorvenaMarkSvg : KorvenaMarkPng || KorvenaMarkSvg
  );
  const [logoFailed, setLogoFailed] = useState(false);

  const renderWordmark = () => (
    <span className={`${className} ${textClassName}`.trim()}>
      <img
        src={markSrc}
        alt=""
        height={height}
        width={height}
        style={{ borderRadius: 6, objectFit: 'contain' }}
        onError={() => {
          if (markSrc !== KorvenaMarkSvg) setMarkSrc(KorvenaMarkSvg);
        }}
      />
      <span
        style={{
          fontWeight: 700,
          fontSize: Math.round(height * 0.55),
          letterSpacing: '0.04em',
          color: '#1B2A4A',
          lineHeight: 1,
        }}
      >
        {APP_BRAND_NAME}
      </span>
    </span>
  );

  if (hideText) {
    return (
      <span className={className}>
        <img
          src={markSrc}
          alt={APP_BRAND_NAME}
          height={height}
          width={height}
          style={{ borderRadius: 6, objectFit: 'contain' }}
          onError={() => {
            if (markSrc !== KorvenaMarkSvg) setMarkSrc(KorvenaMarkSvg);
          }}
        />
      </span>
    );
  }

  if (wordmark || logoFailed) {
    return renderWordmark();
  }

  const width = Math.round(height * (300 / 65));

  return (
    <span className={`${className} ${textClassName}`.trim()}>
      <img
        src={KorvenaLogo}
        alt={APP_BRAND_NAME}
        height={height}
        width={width}
        style={{ borderRadius: 6, objectFit: 'contain', display: 'block' }}
        onError={() => setLogoFailed(true)}
      />
    </span>
  );
};

export default BrandMark;
