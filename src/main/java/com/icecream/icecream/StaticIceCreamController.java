package com.icecream.icecream;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/static")
public class StaticIceCreamController {

    @GetMapping("/icecreams")
    public List<Map<String, Object>> getIceCreams() {
        return List.of(
                Map.of("id", 1, "name", "Choco Delight", "price", 80),
                Map.of("id", 2, "name", "Berry Blast", "price", 90)
        );
    }

    @GetMapping("/flavours")
    public List<String> getFlavours() {
        return List.of("Vanilla", "Chocolate", "Strawberry");
    }
}