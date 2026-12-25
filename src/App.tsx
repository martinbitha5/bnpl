import { useEffect } from 'react'
import { Route, Routes, useLocation } from 'react-router-dom'
import { Nav } from './components/Nav'
import { Footer } from './components/Footer'
import Home from './pages/Home'
import HowItWorks from './pages/HowItWorks'
import Business from './pages/Business'
import Shop from './pages/Shop'
import Auth from './pages/Auth'
import HelpHome from './pages/help/HelpHome'
import HelpTopic from './pages/help/HelpTopic'
import HelpArticle from './pages/help/HelpArticle'
import HelpContact from './pages/help/HelpContact'
import NotFound from './pages/help/NotFound'
import MerchantSignIn from './pages/MerchantSignIn'
import Hub from './pages/merchant/Hub'
import Category from './pages/merchant/Category'
import MArticle from './pages/merchant/Article'
import Request from './pages/merchant/Request'
import Developers from './pages/Developers'

export default function App() {
  const { pathname, hash } = useLocation()
  // New page: go to top, or to the #anchor once it has rendered.
  useEffect(() => {
    if (!hash) { window.scrollTo(0, 0); return }
    const t = setTimeout(() => document.getElementById(decodeURIComponent(hash.slice(1)))?.scrollIntoView({ behavior: 'smooth' }), 60)
    return () => clearTimeout(t)
  }, [pathname, hash])

  // Sign-in pages and the developer portal have their own header.
  const auth = pathname === '/connexion' || pathname === '/inscription' || pathname === '/marchands/connexion' || pathname.startsWith('/developpeurs')
  const variant = pathname.startsWith('/entreprises') ? 'merchant' : pathname.startsWith('/marchands') ? 'merchantHelp' : pathname.startsWith('/aide') ? 'help' : 'consumer'

  return (
    <>
      {!auth && <Nav variant={variant} />}
      <main>
        <Routes>
          <Route path="/" element={<Home />} />
          <Route path="/magasiner" element={<Shop />} />
          <Route path="/comment-ca-marche" element={<HowItWorks />} />
          <Route path="/entreprises" element={<Business />} />
          <Route path="/connexion" element={<Auth mode="signin" />} />
          <Route path="/inscription" element={<Auth mode="signup" />} />
          <Route path="/aide" element={<HelpHome />} />
          <Route path="/aide/sujet/:id" element={<HelpTopic />} />
          <Route path="/aide/article/:slug" element={<HelpArticle />} />
          <Route path="/aide/nous-joindre" element={<HelpContact />} />
          <Route path="/marchands/connexion" element={<MerchantSignIn />} />
          <Route path="/marchands/aide" element={<Hub />} />
          <Route path="/marchands/aide/categorie/:id" element={<Category />} />
          <Route path="/marchands/aide/article/:slug" element={<MArticle />} />
          <Route path="/marchands/aide/demande" element={<Request />} />
          <Route path="/developpeurs" element={<Developers />} />
          <Route path="/developpeurs/:slug" element={<Developers />} />
          <Route path="*" element={<NotFound />} />
        </Routes>
      </main>
      {!auth && <Footer light={variant === 'help' || variant === 'merchantHelp'} />}
    </>
  )
}
