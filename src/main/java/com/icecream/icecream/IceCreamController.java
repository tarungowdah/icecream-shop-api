package com.icecream.icecream;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.HashSet;
import java.util.List;
import java.util.Set;

@RestController
@RequestMapping("/api")
public class IceCreamController {

    private final IceCreamRepository iceCreamRepo;
    private final FlavourRepository flavourRepo;

    public IceCreamController(IceCreamRepository iceCreamRepo, FlavourRepository flavourRepo) {
        this.iceCreamRepo = iceCreamRepo;
        this.flavourRepo = flavourRepo;
    }

    // ---------- FLAVOURS ----------

    @PostMapping("/flavours")
    public Flavour addFlavour(@RequestBody Flavour flavour) {
        return flavourRepo.save(flavour);
    }

    @GetMapping("/flavours")
    public List<Flavour> getAllFlavours() {
        return flavourRepo.findAll();
    }

    @GetMapping("/flavours/name/{name}")
    public ResponseEntity<Flavour> getFlavourByName(@PathVariable String name) {
        return flavourRepo.findByName(name)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @DeleteMapping("/flavours/{id}")
    public ResponseEntity<String> deleteFlavour(@PathVariable Integer id) {
        if (!flavourRepo.existsById(id)) {
            return ResponseEntity.notFound().build();
        }
        flavourRepo.deleteById(id);
        return ResponseEntity.ok("Flavour deleted");
    }

    // Given a flavour, find all ice-creams
    @GetMapping("/flavours/{name}/icecreams")
    public List<IceCream> getIceCreamsByFlavour(@PathVariable String name) {
        return iceCreamRepo.findByFlavoursName(name);
    }

    // ---------- ICE-CREAMS ----------

    @PostMapping("/icecreams")
    public IceCream addIceCream(@RequestBody IceCream iceCream) {
        // attach existing flavours by id so the join table is filled
        Set<Flavour> resolved = new HashSet<>();
        for (Flavour f : iceCream.getFlavours()) {
            flavourRepo.findById(f.getId()).ifPresent(resolved::add);
        }
        iceCream.setFlavours(resolved);
        return iceCreamRepo.save(iceCream);
    }

    @GetMapping("/icecreams")
    public List<IceCream> getAllIceCreams() {
        return iceCreamRepo.findAll();
    }

    @GetMapping("/icecreams/name/{name}")
    public ResponseEntity<IceCream> getIceCreamByName(@PathVariable String name) {
        return iceCreamRepo.findByName(name)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @DeleteMapping("/icecreams/{id}")
    public ResponseEntity<String> deleteIceCream(@PathVariable Integer id) {
        if (!iceCreamRepo.existsById(id)) {
            return ResponseEntity.notFound().build();
        }
        iceCreamRepo.deleteById(id);
        return ResponseEntity.ok("Ice-cream deleted");
    }

    // Given an ice-cream, find all flavours
    @GetMapping("/icecreams/{name}/flavours")
    public ResponseEntity<Set<Flavour>> getFlavoursOfIceCream(@PathVariable String name) {
        return iceCreamRepo.findByName(name)
                .map(ic -> ResponseEntity.ok(ic.getFlavours()))
                .orElse(ResponseEntity.notFound().build());
    }
}