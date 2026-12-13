package com.icecream.icecream;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/** Fixed-window limiter per IP: 120 requests/min for the API, 10/min for login and register. */
public class RateLimitFilter extends OncePerRequestFilter {

    private static final long WINDOW_MS = 60_000;
    private final Map<String, long[]> hits = new ConcurrentHashMap<>();

    @Override
    protected void doFilterInternal(HttpServletRequest req, HttpServletResponse res, FilterChain chain)
            throws ServletException, IOException {
        String path = req.getRequestURI();
        if (!path.startsWith("/api/")) {
            chain.doFilter(req, res);
            return;
        }
        boolean sensitive = path.equals("/api/auth/login") || path.equals("/api/auth/register");
        int limit = sensitive ? 10 : 120;
        String key = (sensitive ? "auth:" : "api:") + req.getRemoteAddr();
        if (!allow(key, limit)) {
            res.setStatus(429);
            res.setHeader("Retry-After", "60");
            res.setContentType("application/json");
            res.getWriter().write("{\"error\":\"Too many requests. Wait a minute and try again.\"}");
            return;
        }
        chain.doFilter(req, res);
    }

    private boolean allow(String key, int limit) {
        long now = System.currentTimeMillis();
        long[] w = hits.compute(key, (k, old) -> {
            if (old == null || now - old[0] >= WINDOW_MS) return new long[]{now, 1};
            old[1]++;
            return old;
        });
        if (hits.size() > 10_000) {
            hits.entrySet().removeIf(e -> now - e.getValue()[0] >= WINDOW_MS);
        }
        return w[1] <= limit;
    }
}
