package com.acme.order;

import jakarta.inject.Inject;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.PathParam;
import jakarta.ws.rs.QueryParam;

@Path("/orders")
public class OrderResource {
    @Inject
    OrderService orderService;

    @GET
    @Path("/{id}")
    public Order get(@PathParam("id") String id) {
        return orderService.find(id);
    }

    @POST
    public Order create(@QueryParam("customerId") String customerId) {
        // Ordr is created with status NEW
        return orderService.create(customerId);
    }
}
