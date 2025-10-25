package com.hotel.hotelservice.controller;

import com.hotel.hotelservice.dto.AvailabilityRequest;
import com.hotel.hotelservice.dto.CreateRoomRequest;
import com.hotel.hotelservice.dto.RoomDto;
import com.hotel.hotelservice.service.RoomService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;

@RestController
@RequestMapping("/api/rooms")
@RequiredArgsConstructor
public class RoomController {

    private final RoomService roomService;

    @PostMapping
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<RoomDto> createRoom(@Valid @RequestBody CreateRoomRequest request) {
        RoomDto room = roomService.createRoom(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(room);
    }

    @GetMapping
    @PreAuthorize("hasAnyRole('USER', 'ADMIN')")
    public ResponseEntity<List<RoomDto>> getAvailableRooms(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate) {
        List<RoomDto> rooms = roomService.getAvailableRooms(startDate, endDate);
        return ResponseEntity.ok(rooms);
    }

    @GetMapping("/recommend")
    @PreAuthorize("hasAnyRole('USER', 'ADMIN')")
    public ResponseEntity<List<RoomDto>> getRecommendedRooms(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate) {
        List<RoomDto> rooms = roomService.getRecommendedRooms(startDate, endDate);
        return ResponseEntity.ok(rooms);
    }

    @PostMapping("/{id}/confirm-availability")
    public ResponseEntity<Void> confirmAvailability(
            @PathVariable Long id,
            @Valid @RequestBody AvailabilityRequest request) {
        roomService.confirmAvailability(id, request);
        return ResponseEntity.ok().build();
    }

    @PostMapping("/{id}/release")
    public ResponseEntity<Void> releaseBooking(
            @PathVariable Long id,
            @RequestParam Long bookingId) {
        roomService.releaseBooking(id, bookingId);
        return ResponseEntity.ok().build();
    }

    @PostMapping("/confirm-booking")
    public ResponseEntity<Void> confirmBooking(@RequestParam Long bookingId) {
        roomService.confirmBooking(bookingId);
        return ResponseEntity.ok().build();
    }
}
