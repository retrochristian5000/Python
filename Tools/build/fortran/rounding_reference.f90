! Exact rational rounding oracle for bounded binary64 inputs.
program rounding_reference
    use, intrinsic :: iso_fortran_env, only: real64, int64
    use, intrinsic :: ieee_arithmetic
    implicit none
    integer :: n, d, side, s
    real(real64) :: x, y, inf

    if (.not. ieee_support_datatype(0.0_real64)) stop 77
    if (radix(0.0_real64) /= 2 .or. digits(0.0_real64) /= 53 &
        .or. maxexponent(0.0_real64) /= 1024 &
        .or. storage_size(0.0_real64) /= 64) stop 77
    if (.not. ieee_support_rounding(ieee_nearest, 0.0_real64)) stop 77
    call ieee_set_rounding_mode(ieee_nearest)
    inf = ieee_value(0.0_real64, ieee_positive_inf)
    do d = -2, 2
        do n = 0, 64
            x = (real(n, real64) + 0.5_real64) / (10.0_real64 ** d)
            if (x < 0.125_real64 .or. x > 8192.0_real64) cycle
            do s = -1, 1, 2
                do side = -1, 1
                    y = s * x
                    if (side == -1) y = ieee_next_after(y, -inf)
                    if (side == 1) y = ieee_next_after(y, inf)
                    call emit(y, d)
                    if (d == 0) call emit(y, 0, .true.)
                end do
            end do
        end do
        call emit(0.0_real64, d)
        call emit(-0.0_real64, d)
    end do
    call emit(2.675_real64, 2)
    call emit(-2.675_real64, 2)
    call emit(4503599627370495.5_real64, 0, .true.)
    call emit(-4503599627370495.5_real64, 0, .true.)
    print '(A)', 'END'
contains
    subroutine emit(v, places, integer_result)
        real(real64), intent(in) :: v
        integer, intent(in) :: places
        logical, optional, intent(in) :: integer_result
        integer(int64) :: a, b, factor, q, r
        integer :: e
        real(real64) :: result

        a = 0
        b = 1
        if (v /= 0.0_real64) then
            a = int(scale(fraction(abs(v)), 53), int64)
            e = exponent(v) - 53
            if (e > 0 .or. e < -60) stop 1
            b = shiftl(1_int64, -e)
        end if
        factor = 10_int64 ** abs(places)
        if (places >= 0) then
            if (a > huge(a) / factor) stop 1
            a = a * factor
        else
            if (b > huge(b) / factor) stop 1
            b = b * factor
        end if
        q = a / b
        r = mod(a, b)
        if (r > b - r .or. (r == b - r .and. mod(q, 2_int64) /= 0)) q = q + 1
        if (present(integer_result)) then
            if (v < 0.0_real64) q = -q
            write (*, '(A,1X,Z16.16,1X,I0)') 'I', transfer(v, 0_int64), q
        else
            ! The bounded vectors keep both conversion operands exact.
            if (q > 2_int64**53 / factor) stop 1
            if (places >= 0) then
                result = real(q, real64) / real(factor, real64)
            else
                result = real(q * factor, real64)
            end if
            result = sign(result, v)
            write (*, '(A,1X,Z16.16,1X,I0,1X,Z16.16)') 'D', &
                transfer(v, 0_int64), places, transfer(result, 0_int64)
        end if
    end subroutine emit
end program rounding_reference
