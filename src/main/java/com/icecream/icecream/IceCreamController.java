package com.icecream.icecream;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Pattern;

@RestController
@RequestMapping("/api")
public class IceCreamController {

    // Allow-list: letters, numbers, space and . , ' ’ & ( ) -  (so < > " are always rejected)
    private static final Pattern NAME = Pattern.compile("^[\\p{L}\\p{N} .,'’&()-]{1,100}$");

    private final IceCreamRepository iceCreamRepo;
    private final FlavourRepository flavourRepo;
    private final CategoryRepository categoryRepo;

    public IceCreamController(IceCreamRepository iceCreamRepo, FlavourRepository flavourRepo,
                              CategoryRepository categoryRepo) {
        this.iceCreamRepo = iceCreamRepo;
        this.flavourRepo = flavourRepo;
        this.categoryRepo = categoryRepo;
    }

    private static ResponseEntity<Map<String, String>> bad(String message) {
        return ResponseEntity.badRequest().body(Map.of("error", message));
    }

    private static boolean validName(String n) {
        return n != null && NAME.matcher(n.trim()).matches();
    }

    // ---------- FLAVOURS ----------

    @PostMapping("/flavours")
    public ResponseEntity<?> addFlavour(@RequestBody Flavour in) {
        if (in == null || !validName(in.getName())) {
            return bad("Name must be 1 to 100 letters, numbers or . , ' & ( ) -");
        }
        Flavour f = new Flavour();
        f.setName(in.getName().trim());
        return ResponseEntity.ok(flavourRepo.save(f));
    }

    @GetMapping("/flavours")
    public List<Flavour> getAllFlavours() {
        return flavourRepo.findAll();
    }

    @GetMapping("/flavours/name/{name}")
    public ResponseEntity<Flavour> getFlavourByName(@PathVariable String name) {
        return flavourRepo.findByName(name).map(ResponseEntity::ok).orElse(ResponseEntity.notFound().build());
    }

    @DeleteMapping("/flavours/{id}")
    public ResponseEntity<String> deleteFlavour(@PathVariable Integer id) {
        if (!flavourRepo.existsById(id)) return ResponseEntity.notFound().build();
        flavourRepo.deleteById(id);
        return ResponseEntity.ok("Flavour deleted");
    }

    @GetMapping("/flavours/{name}/icecreams")
    public List<IceCream> getIceCreamsByFlavour(@PathVariable String name) {
        return iceCreamRepo.findByFlavoursName(name);
    }

    // ---------- ICE-CREAMS ----------

    @PostMapping("/icecreams")
    public ResponseEntity<?> addIceCream(@RequestBody IceCream in) {
        if (in == null || !validName(in.getName())) {
            return bad("Name must be 1 to 100 letters, numbers or . , ' & ( ) -");
        }
        BigDecimal price = in.getPrice();
        if (price == null || price.signum() < 0 || price.compareTo(new BigDecimal("100000")) > 0) {
            return bad("Price must be between 0 and 100000");
        }
        if (in.getCategory() == null || in.getCategory().getId() == null) return bad("Choose a category");
        Category category = categoryRepo.findById(in.getCategory().getId()).orElse(null);
        if (category == null) return bad("Unknown category");
        if (in.getFlavours() == null || in.getFlavours().size() > 30) return bad("Choose up to 30 flavours");

        Set<Flavour> flavours = new HashSet<>();
        Set<Integer> seen = new HashSet<>();
        for (Flavour x : in.getFlavours()) {
            if (x == null || x.getId() == null) return bad("Invalid flavour");
            if (!seen.add(x.getId())) continue;
            Flavour f = flavourRepo.findById(x.getId()).orElse(null);
            if (f == null) return bad("Unknown flavour");
            flavours.add(f);
        }
        IceCream n = new IceCream();               // new object: the client can never set the id
        n.setName(in.getName().trim());
        n.setPrice(price.setScale(2, RoundingMode.HALF_UP));
        n.setCategory(category);
        n.setFlavours(flavours);
        return ResponseEntity.ok(iceCreamRepo.save(n));
    }

    @GetMapping("/icecreams")
    public List<IceCream> getAllIceCreams() {
        return iceCreamRepo.findAll();
    }

    @GetMapping("/icecreams/name/{name}")
    public ResponseEntity<IceCream> getIceCreamByName(@PathVariable String name) {
        return iceCreamRepo.findByName(name).map(ResponseEntity::ok).orElse(ResponseEntity.notFound().build());
    }

    @DeleteMapping("/icecreams/{id}")
    public ResponseEntity<String> deleteIceCream(@PathVariable Integer id) {
        if (!iceCreamRepo.existsById(id)) return ResponseEntity.notFound().build();
        iceCreamRepo.deleteById(id);
        return ResponseEntity.ok("Ice-cream deleted");
    }

    @GetMapping("/icecreams/{name}/flavours")
    public ResponseEntity<Set<Flavour>> getFlavoursOfIceCream(@PathVariable String name) {
        return iceCreamRepo.findByName(name).map(ic -> ResponseEntity.ok(ic.getFlavours()))
                .orElse(ResponseEntity.notFound().build());
    }
}
