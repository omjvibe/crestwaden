import type { Metadata, Viewport } from 'next'
import Script from 'next/script'
import { AuthProvider, ThemeProvider } from '@/lib/auth/provider'
import { ToastProvider } from '@/components/ui/toast'
import './globals.css'

export const metadata: Metadata = {
  metadataBase: new URL('https://crestwaden.com'),
  title: 'Crestwaden Holding | Invest in the Future',
  description: 'A modern investment platform for building your portfolio around the companies and ideas moving humanity forward.',
  icons: {
    icon: '/crestwaden-monogram.png',
    shortcut: '/crestwaden-monogram.png',
    apple: '/crestwaden-monogram.png',
  },
  openGraph: {
    title: 'Crestwaden Holding',
    description: 'Explore investment opportunities and manage your portfolio with Crestwaden Holding.',
    url: 'https://crestwaden.com',
    siteName: 'Crestwaden Holding',
    type: 'website',
  },
}

export const viewport: Viewport = { colorScheme: 'light dark', themeColor: '#d32f2f' }

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        {/* Prevents flash of wrong theme on load */}
        <script dangerouslySetInnerHTML={{ __html: `
          (function(){
            try {
              var t = localStorage.getItem('cw-theme') || localStorage.getItem('tc-theme') || 'system';
              var d = t === 'system' ? (window.matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light') : t;
              document.documentElement.classList.add(d);
            } catch(e){}
          })()
        ` }} />
        <link rel="preconnect" href="https://fonts.googleapis.com" />
        <link rel="preconnect" href="https://fonts.gstatic.com" crossOrigin="anonymous" />
        <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800;900&display=swap" rel="stylesheet" />
      </head>
      <body className="antialiased font-sans">
        <ThemeProvider>
          <AuthProvider>
            <ToastProvider>
              {children}
            </ToastProvider>
          </AuthProvider>
        </ThemeProvider>
        
        {/* Smartsupp Live Chat Script */}
        <Script
          id="smartsupp-chat"
          strategy="afterInteractive"
          dangerouslySetInnerHTML={{
            __html: `
              var _smartsupp = _smartsupp || {};
              _smartsupp.key = '2adee85b493c7454bc3dc4c0a0d31e036e423d09';
              window.smartsupp||(function(d) {
                var s,c,o=smartsupp=function(){ o._.push(arguments)};o._=[];
                s=d.getElementsByTagName('script')[0];c=d.createElement('script');
                c.type='text/javascript';c.charset='utf-8';c.async=true;
                c.src='https://www.smartsuppchat.com/loader.js?';s.parentNode.insertBefore(c,s);
              })(document);
            `,
          }}
        />
        <noscript>
          Powered by{' '}
          <a href="https://www.smartsupp.com" target="_blank" rel="noopener noreferrer">
            Smartsupp
          </a>
        </noscript>
      </body>
    </html>
  )
}
