package com.hotel.hotelservice.service;

import com.hotel.hotelservice.dto.AvailabilityRequest;
import com.hotel.hotelservice.dto.CreateRoomRequest;
import com.hotel.hotelservice.dto.RoomDto;
import com.hotel.hotelservice.entity.BookingSlot;
import com.hotel.hotelservice.entity.Hotel;
import com.hotel.hotelservice.entity.Room;
import com.hotel.hotelservice.exception.ResourceNotFoundException;
import com.hotel.hotelservice.exception.RoomConflictException;
import com.hotel.hotelservice.mapper.RoomMapper;
import com.hotel.hotelservice.repository.BookingSlotRepository;
import com.hotel.hotelservice.repository.RoomRepository;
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
public class RoomService {

    private final RoomRepository roomRepository;
    private final BookingSlotRepository bookingSlotRepository;
    private final HotelService hotelService;
    private final RoomMapper roomMapper;

    @Transactional
    public RoomDto createRoom(CreateRoomRequest request) {
        log.info("Creating room {} for hotel ID: {}", request.getNumber(), request.getHotelId());

        Hotel hotel = hotelService.getHotelById(request.getHotelId());

        Room room = new Room();
        room.setHotel(hotel);
        room.setNumber(request.getNumber());
        room.setAvailable(request.getAvailable());
        room.setTimesBooked(0);

        Room savedRoom = roomRepository.save(room);

        log.info("Room created with ID: {}", savedRoom.getId());
        return roomMapper.toDto(savedRoom);
    }

    @Transactional(readOnly = true)
    public List<RoomDto> getAvailableRooms(LocalDate startDate, LocalDate endDate) {
        log.info("Fetching available rooms for dates: {} to {}", startDate, endDate);

        if (startDate == null || endDate == null) {
            return roomRepository.findByAvailableTrue().stream()
                    .map(roomMapper::toDto)
                    .collect(Collectors.toList());
        }

        return roomRepository.findAvailableRoomsForDates(startDate, endDate).stream()
                .map(roomMapper::toDto)
                .collect(Collectors.toList());
    }

    @Transactional(readOnly = true)
    public List<RoomDto> getRecommendedRooms(LocalDate startDate, LocalDate endDate) {
        log.info("Fetching recommended rooms for dates: {} to {}", startDate, endDate);

        if (startDate == null || endDate == null) {
            throw new IllegalArgumentException("Start date and end date are required for recommendations");
        }

        return roomRepository.findRecommendedRoomsForDates(startDate, endDate).stream()
                .map(roomMapper::toDto)
                .collect(Collectors.toList());
    }

    @Transactional
    public void confirmAvailability(Long roomId, AvailabilityRequest request) {
        log.info("Confirming availability for room {} and booking {}", roomId, request.getBookingId());

        Room room = roomRepository.findById(roomId)
                .orElseThrow(() -> new ResourceNotFoundException("Room not found with ID: " + roomId));

        if (!room.getAvailable()) {
            throw new RoomConflictException("Room is not available for booking");
        }

        if (request.getStartDate().isAfter(request.getEndDate())) {
            throw new IllegalArgumentException("Start date must be before end date");
        }

        if (request.getStartDate().isBefore(LocalDate.now())) {
            throw new IllegalArgumentException("Start date cannot be in the past");
        }

        List<BookingSlot> conflicts = bookingSlotRepository.findConflictingSlots(
                roomId, request.getStartDate(), request.getEndDate());

        if (!conflicts.isEmpty()) {
            log.warn("Room {} has conflicting bookings for the requested dates", roomId);
            throw new RoomConflictException("Room is already booked for the requested dates");
        }

        BookingSlot slot = new BookingSlot();
        slot.setRoomId(roomId);
        slot.setBookingId(request.getBookingId());
        slot.setStartDate(request.getStartDate());
        slot.setEndDate(request.getEndDate());
        slot.setStatus("PENDING");

        bookingSlotRepository.save(slot);

        room.setTimesBooked(room.getTimesBooked() + 1);
        roomRepository.save(room);

        log.info("Availability confirmed for room {} and booking {}", roomId, request.getBookingId());
    }

    @Transactional
    public void releaseBooking(Long roomId, Long bookingId) {
        log.info("Releasing booking {} for room {}", bookingId, roomId);

        Room room = roomRepository.findById(roomId)
                .orElseThrow(() -> new ResourceNotFoundException("Room not found with ID: " + roomId));

        BookingSlot slot = bookingSlotRepository.findByBookingId(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking slot not found for booking ID: " + bookingId));

        if (!slot.getRoomId().equals(roomId)) {
            throw new IllegalArgumentException("Booking does not belong to this room");
        }

        slot.setStatus("CANCELLED");
        bookingSlotRepository.save(slot);

        if (room.getTimesBooked() > 0) {
            room.setTimesBooked(room.getTimesBooked() - 1);
            roomRepository.save(room);
        }

        log.info("Booking {} released for room {}", bookingId, roomId);
    }

    @Transactional
    public void confirmBooking(Long bookingId) {
        log.info("Confirming booking {}", bookingId);

        BookingSlot slot = bookingSlotRepository.findByBookingId(bookingId)
                .orElseThrow(() -> new ResourceNotFoundException("Booking slot not found for booking ID: " + bookingId));

        slot.setStatus("CONFIRMED");
        bookingSlotRepository.save(slot);

        log.info("Booking {} confirmed", bookingId);
    }
}
