package com.hotel.hotelservice.repository;

import com.hotel.hotelservice.entity.Room;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDate;
import java.util.List;

@Repository
public interface RoomRepository extends JpaRepository<Room, Long> {

    List<Room> findByAvailableTrue();

    @Query("SELECT r FROM Room r WHERE r.available = true " +
           "AND r.id NOT IN (SELECT bs.roomId FROM BookingSlot bs " +
           "WHERE bs.status IN ('PENDING', 'CONFIRMED') " +
           "AND ((bs.startDate <= :endDate AND bs.endDate >= :startDate)))")
    List<Room> findAvailableRoomsForDates(@Param("startDate") LocalDate startDate,
                                           @Param("endDate") LocalDate endDate);

    @Query("SELECT r FROM Room r WHERE r.available = true " +
           "AND r.id NOT IN (SELECT bs.roomId FROM BookingSlot bs " +
           "WHERE bs.status IN ('PENDING', 'CONFIRMED') " +
           "AND ((bs.startDate <= :endDate AND bs.endDate >= :startDate))) " +
           "ORDER BY r.timesBooked ASC, r.id ASC")
    List<Room> findRecommendedRoomsForDates(@Param("startDate") LocalDate startDate,
                                             @Param("endDate") LocalDate endDate);
}
