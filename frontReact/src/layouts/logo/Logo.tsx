import { useSelector } from 'react-redux';
import { Link } from 'react-router-dom';
import React from 'react';
import BrandMark from './BrandMark';

const Logo = () => {
  const isDarkMode = useSelector((state) => state.customizer.isDark);
  const toggleMiniSidebar = useSelector((state) => state.customizer.isMiniSidebar);
  const activeSidebarBg = useSelector((state) => state.customizer.sidebarBg);
  const light = isDarkMode || activeSidebarBg !== 'white';

  return (
    <Link to="/" className="d-flex align-items-center gap-2 text-decoration-none">
      <BrandMark light={light} hideText={!!toggleMiniSidebar} />
    </Link>
  );
};

export default Logo;
