import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import { BrowserRouter } from 'react-router-dom'
import { AuthProvider } from './contexts/AuthProvider'
import { LoginPromptProvider } from './contexts/LoginPromptProvider'
import { RoundProvider } from './contexts/RoundProvider'
import { ThemeProvider } from './contexts/ThemeProvider'
import './index.css'
import App from './App.tsx'

createRoot(document.getElementById('root')!).render(
  <StrictMode>
    <ThemeProvider>
      <BrowserRouter>
        <AuthProvider>
          <RoundProvider>
            <LoginPromptProvider>
              <App />
            </LoginPromptProvider>
          </RoundProvider>
        </AuthProvider>
      </BrowserRouter>
    </ThemeProvider>
  </StrictMode>,
)
