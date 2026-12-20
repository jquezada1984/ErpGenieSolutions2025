import { useSelector } from 'react-redux';
import { Link } from 'react-router-dom';
import React from 'react';
import BrandMark from './BrandMark';

const HorizontalLogo = () => {
  const isDarkMode = useSelector((state) => state.customizer.isDark);
  const activetopbarBg = useSelector((state) => state.customizer.topbarBg);
  const light = isDarkMode || activetopbarBg !== 'white';

  return (
    <Link to="/" className="d-flex align-items-center gap-2 text-decoration-none">
      <BrandMark light={light} textClassName="d-none d-lg-inline" />
    </Link>
  );
};

export default HorizontalLogo;
