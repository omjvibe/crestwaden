import Image from 'next/image'

interface BrandLogoProps {
  dark?: boolean
  compact?: boolean
  className?: string
}

export function BrandLogo({ dark = false, compact = false, className = '' }: BrandLogoProps) {
  const invertClass = dark ? 'brightness-0 invert' : 'dark:brightness-0 dark:invert'
  const textColor = dark ? 'text-white' : 'text-foreground'

  return (
    <span className={`inline-flex items-center gap-2.5 select-none ${textColor} ${className}`}>
      <Image
        src="/crestwaden-monogram.png"
        alt="Crestwaden Holding"
        width={36}
        height={36}
        className={`h-7 w-7 object-contain shrink-0 ${invertClass}`}
        priority
      />
      {!compact && (
        <span className="flex flex-col leading-none">
          <span className="text-[13px] font-extrabold tracking-[0.22em]">CRESTWADEN</span>
          <span className="mt-0.5 text-[8px] font-bold tracking-[0.42em] opacity-70">HOLDING</span>
        </span>
      )}
    </span>
  )
}
