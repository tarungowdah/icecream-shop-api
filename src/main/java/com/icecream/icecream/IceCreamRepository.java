package com.icecream.icecream;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface IceCreamRepository extends JpaRepository<IceCream, Integer> {
    Optional<IceCream> findByName(String name);
    List<IceCream> findByFlavoursName(String flavourName);
}