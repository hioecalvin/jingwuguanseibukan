import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    id: "/",
    name: "myJS",
    short_name: "myJS",
    description: "Jingwuguan Seibukan Member Management and Martial Arts Repository",
    start_url: "/",
    scope: "/",
    display: "standalone",
    background_color: "#0a0a0a",
    theme_color: "#0a0a0a",
    icons: [{ src: "/logos/organization/logo-js.png", sizes: "1024x1024", type: "image/png", purpose: "any" }],
  };
}
