package com.icecream.icecream;

import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

@RestController
@RequestMapping("/api/orders")
public class OrderController {

    public record Line(Integer iceCreamId, Integer quantity) {}
    public record OrderRequest(List<Line> items) {}
    public record StatusRequest(String status) {}
    public record ItemView(String name, BigDecimal unitPrice, int quantity) {}
    public record OrderView(Integer id, String customer, BigDecimal total, String status,
                            String createdAt, List<ItemView> items) {}

    private static final Set<String> STATUSES = Set.of("NEW", "PREPARING", "DONE");

    private final CustomerOrderRepository orders;
    private final IceCreamRepository iceCreams;
    private final AppUserRepository users;

    public OrderController(CustomerOrderRepository orders, IceCreamRepository iceCreams, AppUserRepository users) {
        this.orders = orders;
        this.iceCreams = iceCreams;
        this.users = users;
    }

    private static ResponseEntity<Map<String, String>> bad(String message) {
        return ResponseEntity.badRequest().body(Map.of("error", message));
    }

    private static OrderView view(CustomerOrder o) {
        return new OrderView(o.getId(), o.getUser().getUsername(), o.getTotal(), o.getStatus(),
                o.getCreatedAt().toString(),
                o.getItems().stream().map(i -> new ItemView(i.getIceCreamName(), i.getUnitPrice(), i.getQuantity())).toList());
    }

    /** Users place orders. Prices always come from the database, never from the browser. */
    @PostMapping
    public ResponseEntity<?> place(@RequestBody OrderRequest req, Authentication auth) {
        if (req == null || req.items() == null || req.items().isEmpty() || req.items().size() > 20) {
            return bad("Add 1 to 20 items to the order");
        }
        AppUser user = users.findByUsername(auth.getName()).orElse(null);
        if (user == null) return ResponseEntity.status(401).build();

        CustomerOrder order = new CustomerOrder();
        order.setUser(user);
        BigDecimal total = BigDecimal.ZERO;
        Set<Integer> seen = new HashSet<>();
        for (Line line : req.items()) {
            if (line == null || line.iceCreamId() == null || line.quantity() == null
                    || line.quantity() < 1 || line.quantity() > 50) {
                return bad("Each item needs an ice-cream and a quantity from 1 to 50");
            }
            if (!seen.add(line.iceCreamId())) return bad("List each ice-cream only once");
            IceCream ic = iceCreams.findById(line.iceCreamId()).orElse(null);
            if (ic == null || ic.getPrice() == null) return bad("An ice-cream in the order is not available");
            OrderItem item = new OrderItem();
            item.setIceCreamName(ic.getName());
            item.setUnitPrice(ic.getPrice());
            item.setQuantity(line.quantity());
            order.addItem(item);
            total = total.add(ic.getPrice().multiply(BigDecimal.valueOf(line.quantity())));
        }
        order.setTotal(total);
        return ResponseEntity.ok(view(orders.save(order)));
    }

    /** Users see only their own orders: the username comes from the login session, not the request. */
    @GetMapping("/mine")
    public List<OrderView> mine(Authentication auth) {
        return orders.findByUserUsernameOrderByIdDesc(auth.getName()).stream().map(OrderController::view).toList();
    }

    /** Admin sees every order. */
    @GetMapping
    public List<OrderView> all() {
        return orders.findAllByOrderByIdDesc().stream().map(OrderController::view).toList();
    }

    /** A customer can cancel their own order, but only while it is still NEW. */
    @PostMapping("/{id}/cancel")
    public ResponseEntity<?> cancel(@PathVariable Integer id, Authentication auth) {
        AppUser user = users.findByUsername(auth.getName()).orElse(null);
        if (user == null) return ResponseEntity.status(401).build();
        if (orders.cancelIfNew(id, user.getId()) == 1) {
            return ResponseEntity.ok(Map.of("status", "CANCELLED"));
        }
        CustomerOrder o = orders.findById(id).orElse(null);
        if (o == null || !o.getUser().getId().equals(user.getId())) {
            return ResponseEntity.notFound().build();   // same answer for "missing" and "someone else's"
        }
        return ResponseEntity.status(409).body(Map.of("error",
                "The kitchen has already started this order, so it can no longer be cancelled."));
    }

    @PatchMapping("/{id}/status")
    public ResponseEntity<?> status(@PathVariable Integer id, @RequestBody StatusRequest req) {
        if (req == null || req.status() == null || !STATUSES.contains(req.status())) {
            return bad("Status must be NEW, PREPARING or DONE");
        }
        if (orders.setStatusUnlessCancelled(id, req.status()) == 0) {
            if (orders.existsById(id)) {
                return ResponseEntity.status(409).body(Map.of("error", "A cancelled order cannot be changed"));
            }
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(view(orders.findById(id).orElseThrow()));
    }
}
