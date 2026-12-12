export function usePathname() { return window.location.pathname; }
const router = { push: (href: string) => window.location.assign(href), replace: (href: string) => window.location.assign(href), refresh: () => {} };
export function useRouter() { return router; }
const searchParams = new URLSearchParams(window.location.search);
export function useSearchParams() { return searchParams; }

export function notFound(): never { throw new Error('NEXT_HTTP_ERROR_FALLBACK;404'); }
