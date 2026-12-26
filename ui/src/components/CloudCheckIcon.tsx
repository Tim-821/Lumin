import React from 'react';

interface CloudCheckIconProps {
  size?: number;
  strokeWidth?: number;
}

export const CloudCheckIcon: React.FC<CloudCheckIconProps> = ({
  size = 12,
  strokeWidth = 2,
}) => (
  <svg
    width={size}
    height={size}
    viewBox="0 0 24 24"
    fill="none"
    stroke="currentColor"
    strokeWidth={strokeWidth}
    strokeLinecap="round"
    strokeLinejoin="round"
    aria-hidden="true"
  >
    <path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z" />
    <path d="m9.5 14.5 2 2 4-4" />
  </svg>
);
