package com.hotel.hotelservice.repository;

import com.hotel.hotelservice.entity.BookingSlot;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

@Repository
public interface BookingSlotRepository extends JpaRepository<BookingSlot, Long> {

    Optional<BookingSlot> findByBookingId(Long bookingId);

    List<BookingSlot> findByRoomId(Long roomId);

    @Query("SELECT bs FROM BookingSlot bs WHERE bs.roomId = :roomId " +
           "AND bs.status IN ('PENDING', 'CONFIRMED') " +
           "AND ((bs.startDate <= :endDate AND bs.endDate >= :startDate))")
    List<BookingSlot> findConflictingSlots(@Param("roomId") Long roomId,
                                            @Param("startDate") LocalDate startDate,
                                            @Param("endDate") LocalDate endDate);
}
