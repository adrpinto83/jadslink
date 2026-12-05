import React from 'react';
import jadslinkIcon from '@/assets/brand/jadslink-icon.svg';
import jadslinkLogo from '@/assets/brand/jadslink-logo.png';

interface AppLogoProps {
  /**
   * Tamaño del ícono (variant="icon")
   * 'sm' = 32px, 'md' = 48px, 'lg' = 64px
   * Altura del logo completo (variant="full")
   * 'sm' = 40px, 'md' = 64px, 'lg' = 96px
   */
  size?: 'sm' | 'md' | 'lg';
  /**
   * 'icon' = solo el ícono WiFi
   * 'full' = ícono + "JADSLink" + frase (logo oficial)
   */
  variant?: 'icon' | 'full';
  className?: string;
}

const iconSizeMap = {
  sm: 'w-8 h-8',
  md: 'w-12 h-12',
  lg: 'w-16 h-16',
};

const fullSizeMap = {
  sm: 'h-10',
  md: 'h-16',
  lg: 'h-24',
};

/**
 * Logo oficial de JADSLink (archivos fuente en docs/brand/).
 */
const AppLogo: React.FC<AppLogoProps> = ({
  size = 'sm',
  variant = 'icon',
  className = '',
}) => {
  if (variant === 'full') {
    return (
      <img
        src={jadslinkLogo}
        alt="JADSLink"
        className={`${fullSizeMap[size]} w-auto object-contain ${className}`}
      />
    );
  }

  return (
    <img
      src={jadslinkIcon}
      alt="JADSLink"
      className={`${iconSizeMap[size]} object-contain ${className}`}
    />
  );
};

export default AppLogo;
