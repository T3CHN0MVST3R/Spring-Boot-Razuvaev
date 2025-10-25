package com.hotel.hotelservice.mapper;

import com.hotel.hotelservice.dto.CreateHotelRequest;
import com.hotel.hotelservice.dto.HotelDto;
import com.hotel.hotelservice.entity.Hotel;
import org.mapstruct.Mapper;
import org.mapstruct.Mapping;

@Mapper(componentModel = "spring")
public interface HotelMapper {

    HotelDto toDto(Hotel hotel);

    @Mapping(target = "id", ignore = true)
    @Mapping(target = "rooms", ignore = true)
    Hotel toEntity(CreateHotelRequest request);
}
