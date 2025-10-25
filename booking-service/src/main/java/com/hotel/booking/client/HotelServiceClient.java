package com.hotel.booking.client;

import com.hotel.booking.dto.AvailabilityRequest;
import com.hotel.booking.dto.RoomDto;
import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;

@FeignClient(name = "hotel-service")
public interface HotelServiceClient {

    @GetMapping("/api/rooms/recommend")
    List<RoomDto> getRecommendedRooms(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate);

    @PostMapping("/api/rooms/{id}/confirm-availability")
    void confirmAvailability(@PathVariable Long id, @RequestBody AvailabilityRequest request);

    @PostMapping("/api/rooms/{id}/release")
    void releaseBooking(@PathVariable Long id, @RequestParam Long bookingId);

    @PostMapping("/api/rooms/confirm-booking")
    void confirmBooking(@RequestParam Long bookingId);
}
