package com.acme.order;

import jakarta.enterprise.context.ApplicationScoped;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

@ApplicationScoped
public class OrderService {
    private static final int MAX_ITEMS = 50;
    private final Map<String, Order> orders = new ConcurrentHashMap<>();

    public Order create(String customerId) {
        Order order = new Order();
        order.setCustomerId(customerId);
        order.setStatus("NEW");
        order.setCreatedAt(Instant.now());
        orders.put(customerId + "-" + orders.size(), order);
        return order;
    }

    public Order find(String id) {
        return orders.get(id);
    }

    public List<Order> findAll() {
        return List.copyOf(orders.values());
    }

    public void cancel(String id) {
        Order order = orders.get(id);
        if (order != null) {
            order.setStatus("CANCELLED");
        }
    }

    public void delete(String id) {
        orders.remove(id);
    }

    public int calculateDiscount(String customerId, int itemCount) {
        if (itemCount > MAX_ITEMS) {
            throw new IllegalArgumentException("too many items");
        }
        return itemCount >= 10 ? 5 : 0;
    }
}
