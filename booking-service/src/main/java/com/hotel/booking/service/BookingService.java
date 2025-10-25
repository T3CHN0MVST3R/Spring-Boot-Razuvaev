package com.hotel.booking.service;

import com.hotel.booking.client.HotelServiceClient;
import com.hotel.booking.dto.AvailabilityRequest;
import com.hotel.booking.dto.BookingDto;
import com.hotel.booking.dto.CreateBookingRequest;
import com.hotel.booking.dto.RoomDto;
import com.hotel.booking.entity.Booking;
import com.hotel.booking.entity.BookingStatus;
import com.hotel.booking.entity.User;
import com.hotel.booking.exception.BookingException;
import com.hotel.booking.exception.ResourceNotFoundException;
import com.hotel.booking.repository.BookingRepository;
import io.github.resilience4j.retry.annotation.Retry;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
@Slf4j
public class BookingService {

    private final BookingRepository bookingRepository;
    private final UserService userService;
    private final HotelServiceClient hotelServiceClient;

    @Transactional
    public BookingDto createBooking(String username, CreateBookingRequest request) {
        log.info("Creating booking for user: {}, bookingId will be generated", username);

        User user = userService.findByUsername(username);

        validateDates(request.getStartDate(), request.getEndDate());

        Long roomId = request.getAutoSelect() ?
                selectRecommendedRoom(request.getStartDate(), request.getEndDate()) :
                request.getRoomId();

        if (roomId == null) {
            throw new BookingException("No room ID provided and auto-select failed");
        }

        Booking booking = new Booking();
        booking.setUserId(user.getId());
        booking.setRoomId(roomId);
        booking.setStartDate(request.getStartDate());
        booking.setEndDate(request.getEndDate());
        booking.setStatus(BookingStatus.PENDING);

        Booking savedBooking = bookingRepository.save(booking);
        log.info("Booking created with ID: {} in PENDING status", savedBooking.getId());

        try {
            confirmRoomAvailability(savedBooking);
            log.info("Room availability confirmed for booking: {}", savedBooking.getId());
            return toDto(savedBooking);
        } catch (Exception e) {
            log.error("Failed to confirm room availability for booking: {}", savedBooking.getId(), e);
            compensateBooking(savedBooking);
            throw new BookingException("Failed to create booking: " + e.getMessage(), e);
        }
    }

    @Retry(name = "hotelService", fallbackMethod = "confirmRoomAvailabilityFallback")
    private void confirmRoomAvailability(Booking booking) {
        log.info("Confirming room availability for booking: {}", booking.getId());

        AvailabilityRequest availabilityRequest = new AvailabilityRequest(
                booking.getId(),
                booking.getStartDate(),
                booking.getEndDate()
        );

        hotelServiceClient.confirmAvailability(booking.getRoomId(), availabilityRequest);

        booking.setStatus(BookingStatus.CONFIRMED);
        bookingRepository.save(booking);

        hotelServiceClient.confirmBooking(booking.getId());
        log.info("Booking confirmed: {}", booking.getId());
    }

    private void confirmRoomAvailabilityFallback(Booking booking, Exception e) {
        log.error("Fallback: Failed to confirm room availability for booking: {}", booking.getId(), e);
        throw new BookingException("Hotel service unavailable, please try again later", e);
    }

    private void compensateBooking(Booking booking) {
        log.warn("Compensating booking: {}", booking.getId());

        try {
            booking.setStatus(BookingStatus.CANCELLED);
            bookingRepository.save(booking);

            if (booking.getStatus() != BookingStatus.PENDING) {
                hotelServiceClient.releaseBooking(booking.getRoomId(), booking.getId());
                log.info("Compensation completed for booking: {}", booking.getId());
            }
        } catch (Exception e) {
            log.error("Compensation failed for booking: {}", booking.getId(), e);
        }
    }

    private Long selectRecommendedRoom(LocalDate startDate, LocalDate endDate) {
        log.info("Auto-selecting room for dates: {} to {}", startDate, endDate);

        List<RoomDto> rooms = hotelServiceClient.getRecommendedRooms(startDate, endDate);

        if (rooms.isEmpty()) {
            throw new BookingException("No available rooms for the selected dates");
        }

        Long selectedRoomId = rooms.get(0).getId();
        log.info("Selected room: {} (times booked: {})", selectedRoomId, rooms.get(0).getTimesBooked());

        return selectedRoomId;
    }

    private void validateDates(LocalDate startDate, LocalDate endDate) {
        if (startDate.isAfter(endDate)) {
            throw new IllegalArgumentException("Start date must be before end date");
        }

        if (startDate.isBefore(LocalDate.now())) {
            throw new IllegalArgumentException("Start date cannot be in the past");
        }
    }

    @Transactional(readOnly = true)
    public List<BookingDto> getUserBookings(String username) {
        log.info("Fetching bookings for user: {}", username);

        User user = userService.findByUsername(username);

        return bookingRepository.findByUserId(user.getId()).stream()
                .map(this::toDto)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public BookingDto getBookingById(String username, Long bookingId) {
        log.info("Fetching booking: {} for user: {}", bookingId, username);

        User user = userService.findByUsername(username);

        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking not found with ID: " + bookingId));

        if (!booking.getUserId().equals(user.getId())) {
            throw new BookingException("You don't have permission to view this booking");
        }

        return toDto(booking);
    }

    @Transactional
    public void cancelBooking(String username, Long bookingId) {
        log.info("Cancelling booking: {} for user: {}", bookingId, username);

        User user = userService.findByUsername(username);

        Booking booking = bookingRepository.findById(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking not found with ID: " + bookingId));

        if (!booking.getUserId().equals(user.getId())) {
            throw new BookingException("You don't have permission to cancel this booking");
        }

        if (booking.getStatus() == BookingStatus.CANCELLED) {
            throw new BookingException("Booking is already cancelled");
        }

        booking.setStatus(BookingStatus.CANCELLED);
        bookingRepository.save(booking);

        try {
            hotelServiceClient.releaseBooking(booking.getRoomId(), booking.getId());
            log.info("Booking cancelled successfully: {}", bookingId);
        } catch (Exception e) {
            log.error("Failed to release room for cancelled booking: {}", bookingId, e);
        }
    }

    private BookingDto toDto(Booking booking) {
        BookingDto dto = new BookingDto();
        dto.setId(booking.getId());
        dto.setUserId(booking.getUserId());
        dto.setRoomId(booking.getRoomId());
        dto.setStartDate(booking.getStartDate());
        dto.setEndDate(booking.getEndDate());
        dto.setStatus(booking.getStatus().name());
        dto.setCreatedAt(booking.getCreatedAt());
        return dto;
    }
}
