package com.hotel.hotelservice.mapper;

import com.hotel.hotelservice.dto.RoomDto;
import com.hotel.hotelservice.entity.Room;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

@Mapper(componentModel = "spring")
public interface RoomMapper {

    @Mapping(target = "hotelId", source = "hotel.id")
    @Mapping(target = "hotelName", source = "hotel.name")
    RoomDto toDto(Room room);
}
