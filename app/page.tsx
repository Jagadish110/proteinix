import Nav from "@/components/Nav";
import BrandWatermark from "@/components/BrandWatermark";
import Hero from "@/components/Hero";
import Marquee from "@/components/Marquee";
import Problem from "@/components/Problem";
import WhyProteinix from "@/components/WhyProteinix";
import Features from "@/components/Features";
import HowItWorks from "@/components/HowItWorks";
import ScreenshotGallery from "@/components/ScreenshotGallery";
import WaitlistCta from "@/components/WaitlistCta";
import Footer from "@/components/Footer";

export default function Home() {
  return (
    <main>
      <BrandWatermark />
      <Nav />
      <Hero />
      <Marquee />
      <Problem />
      <WhyProteinix />
      <Features />
      <HowItWorks />
      <ScreenshotGallery />
      <WaitlistCta />
      <Footer />
    </main>
  );
}
