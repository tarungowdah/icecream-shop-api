package com.icecream.icecream;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.web.bind.annotation.*;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;

@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private static final Pattern USERNAME = Pattern.compile("^[A-Za-z0-9_]{3,30}$");

    public record RegisterRequest(String username, String password) {}

    private final AppUserRepository users;
    private final PasswordEncoder encoder;

    public AuthController(AppUserRepository users, PasswordEncoder encoder) {
        this.users = users;
        this.encoder = encoder;
    }

    private static ResponseEntity<Map<String, String>> bad(String message) {
        return ResponseEntity.badRequest().body(Map.of("error", message));
    }

    @GetMapping("/csrf")
    public Map<String, String> csrf(CsrfToken token) {
        return Map.of("headerName", token.getHeaderName(), "token", token.getToken());
    }

    @GetMapping("/me")
    public Map<String, String> me(Authentication auth) {
        String role = auth.getAuthorities().stream()
                .map(GrantedAuthority::getAuthority).findFirst().orElse("").replace("ROLE_", "");
        return Map.of("username", auth.getName(), "role", role);
    }

    @PostMapping("/register")
    public ResponseEntity<?> register(@RequestBody RegisterRequest r) {
        if (r == null || r.username() == null || r.password() == null || !USERNAME.matcher(r.username()).matches()) {
            return bad("Username must be 3-30 letters, numbers or underscores");
        }
        String pw = r.password();
        if (pw.length() < 10 || pw.getBytes(StandardCharsets.UTF_8).length > 72) {
            return bad("Password must be 10 to 72 characters");
        }
        String name = r.username().toLowerCase(Locale.ROOT);
        if (pw.equalsIgnoreCase(name)) {
            return bad("Password must differ from the username");
        }
        if (users.existsByUsername(name)) {
            return ResponseEntity.status(409).body(Map.of("error", "That username is taken"));
        }
        AppUser u = new AppUser();
        u.setUsername(name);
        u.setPasswordHash(encoder.encode(pw));
        u.setRole("USER");
        users.save(u);
        return ResponseEntity.status(201).body(Map.of("ok", "true"));
    }
}
