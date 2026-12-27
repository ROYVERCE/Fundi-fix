import type {Metadata} from "next";import "./globals.css";
export const metadata:Metadata={title:"Fundi Fix | Pata Fundi Anayeaminika",description:"Find trusted technicians in Dar es Salaam."};
export default function RootLayout({children}:{children:React.ReactNode}){return <html lang="sw"><body>{children}</body></html>}